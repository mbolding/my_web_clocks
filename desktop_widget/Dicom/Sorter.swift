// Sorter — File → Sort into Series Folders…: moves the DICOM files lying loose in a folder
// into subfolders inside it, the way a scanner's own export is laid out. By default there's
// one folder per series name ("T1w_MPR-HCP", "cmrr_mbep2d_diff_PA"), so the many series a
// scanner can make of one scan, like a diffusion run saved a series per direction, stay
// together; or one per series number ("002_t1_mprage_sag"). The files are moved, never copied: inside the same folder that's only a rename,
// so it's quick and needs no extra space however big the folder is. Subfolders already
// there, hidden files and files that aren't DICOM are left where they are. A folder holding
// more than one study gets a folder per study first ("20171012_Smith_John").
//
// Every move is written to a log in the folder (.dicom-sort-log.tsv) as it happens, so Undo
// Sort can put each file back even after a crash partway through.

import SwiftUI
import AppKit

enum SortPlanner {
    struct Group: Identifiable, Sendable {
        /// The folder, relative to the one being sorted, e.g. "002_t1_mprage_sag".
        let id: String
        let title: String
        let detail: String
        let files: [URL]
    }

    struct Plan: Sendable {
        let root: URL
        /// A folder per series name, and a folder per series number.
        let byName: [Group]
        let byNumber: [Group]
        let notDicom: Int
        let studies: Int
        let sortedBefore: Bool
        func groups(byNumber: Bool) -> [Group] { byNumber ? self.byNumber : byName }
        var fileCount: Int { byName.reduce(0) { $0 + $1.files.count } }
        var isEmpty: Bool { byName.isEmpty }
    }

    struct Outcome: Sendable {
        var moved = 0
        var failed: [String] = []
    }

    static let logName = ".dicom-sort-log.tsv"

    static func log(in root: URL) -> URL { root.appendingPathComponent(logName) }

    static func hasLog(_ root: URL) -> Bool { FileManager.default.fileExists(atPath: log(in: root).path) }

    /// The regular files directly in the folder, not in its subfolders, skipping hidden ones.
    static func looseFiles(in root: URL) -> [URL] {
        let items = (try? FileManager.default.contentsOfDirectory(at: root, includingPropertiesForKeys: [.isRegularFileKey],
                                                                  options: [.skipsHiddenFiles])) ?? []
        return items
            .filter { (try? $0.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile) == true }
            .sorted { $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedAscending }
    }

    /// Reads the loose files' headers and works out where each series would go.
    static func plan(_ root: URL, progress: @escaping @Sendable (Double) -> Void) -> Plan {
        let paths = looseFiles(in: root)
        var parsed = [DicomFile?](repeating: nil, count: paths.count)
        let lock = NSLock()
        var done = 0
        parsed.withUnsafeMutableBufferPointer { slots in
            let slots = slots
            DispatchQueue.concurrentPerform(iterations: paths.count) { i in
                slots[i] = try? DicomFile(url: paths[i])
                lock.lock()
                done += 1
                let report = done % 50 == 0
                let fraction = Double(done) / Double(paths.count)
                lock.unlock()
                if report { progress(fraction) }
            }
        }
        let files = parsed.compactMap { $0 }
        let series = Loader.group(files)

        // One folder per study, only when there's more than one.
        var studyOrder: [String] = []
        for s in series where !studyOrder.contains(s.studyKey) { studyOrder.append(s.studyKey) }
        var studyFolders: [String: String] = [:]
        if studyOrder.count > 1 {
            var used: Set<String> = []
            for key in studyOrder {
                let first = series.first { $0.studyKey == key }!
                studyFolders[key] = unique(studyFolderName(first), in: &used)
            }
        }

        // A folder per series number: every series on its own.
        var used: Set<String> = []
        let byNumber = series.map { s -> Group in
            let prefix = studyFolders[s.studyKey].map { $0 + "/" } ?? ""
            let path = unique(prefix + seriesFolderName(s), in: &used)
            return Group(id: path, title: s.displayTitle, detail: s.subtitle, files: s.files.map(\.url))
        }

        // A folder per series name: series with the same description share it, in the
        // order of their first series. Names that differ only in case share it too, as they
        // would on a disk that ignores case.
        var order: [String] = []
        var members: [String: [Series]] = [:]
        for s in series {
            let prefix = studyFolders[s.studyKey].map { $0 + "/" } ?? ""
            let path = prefix + seriesName(s)
            let key = path.lowercased()
            if members[key] == nil { order.append(key) }
            members[key, default: []].append(s)
        }
        let byName = order.map { key -> Group in
            let group = members[key]!
            let first = group[0]
            let prefix = studyFolders[first.studyKey].map { $0 + "/" } ?? ""
            let detail = group.count == 1 ? first.subtitle
                : [first.modality, "\(group.count.formatted()) series", Series.count(group.reduce(0) { $0 + $1.files.count }, "file")]
                    .filter { !$0.isEmpty }.joined(separator: " · ")
            return Group(id: prefix + seriesName(first), title: first.title, detail: detail,
                         files: group.flatMap { $0.files.map(\.url) })
        }
        return Plan(root: root, byName: byName, byNumber: byNumber, notDicom: paths.count - files.count,
                    studies: studyOrder.count, sortedBefore: hasLog(root))
    }

    /// "T1w_MPR-HCP": the series description (or protocol name, or modality), made safe
    /// for a folder name.
    static func seriesName(_ s: Series) -> String {
        let first = s.files[0]
        let name = clean([0x0008_103E, 0x0018_1030].lazy.map { first.string($0) }.first { !$0.isEmpty } ?? s.modality)
        return name.isEmpty ? "series" : name
    }

    /// "002_t1_mprage_sag": the series number, so the folders list in scan order, then its
    /// name.
    static func seriesFolderName(_ s: Series) -> String {
        var name = s.number.map { String(format: "%03d", $0) + "_" + seriesName(s) } ?? seriesName(s)
        if let part = s.part { name += "_part\(part)" }
        return name
    }

    /// "20171012_Smith_John": the study date and patient name (or ID).
    static func studyFolderName(_ s: Series) -> String {
        let first = s.files[0]
        let who = clean(Series.personName(first.string(0x0010_0010)))
        let bits = [clean(first.string(0x0008_0020)), who.isEmpty ? clean(first.string(0x0010_0020)) : who].filter { !$0.isEmpty }
        return bits.isEmpty ? "study" : bits.joined(separator: "_")
    }

    /// Letters, digits, - + and . kept; anything else, spaces included, becomes one "_".
    static func clean(_ text: String) -> String {
        var out = ""
        for ch in text {
            if ch.isLetter || ch.isNumber || "-+.".contains(ch) {
                out.append(ch)
            } else if out.last != "_" {
                out.append("_")
            }
        }
        return String(out.trimmingCharacters(in: CharacterSet(charactersIn: "_.")).prefix(64))
    }

    /// The name, or the name with _2, _3… if it's taken (ignoring case, as APFS usually does).
    static func unique(_ name: String, in used: inout Set<String>) -> String {
        var candidate = name, n = 2
        while used.contains(candidate.lowercased()) {
            candidate = "\(name)_\(n)"
            n += 1
        }
        used.insert(candidate.lowercased())
        return candidate
    }

    /// Moves each group's files into its folder, logging every move as it happens.
    static func move(_ groups: [Group], in root: URL, progress: @escaping @Sendable (Double) -> Void) -> Outcome {
        let fm = FileManager.default
        var outcome = Outcome()
        let logURL = log(in: root)
        if !fm.fileExists(atPath: logURL.path) {
            let header = "# DICOM Viewer's Sort into Series Folders. One line per moved file: folder, name now, name before.\n"
            guard fm.createFile(atPath: logURL.path, contents: Data(header.utf8)) else {
                outcome.failed = ["Couldn’t write the log in this folder, so nothing was moved."]
                return outcome
            }
        }
        guard let log = try? FileHandle(forWritingTo: logURL) else {
            outcome.failed = ["Couldn’t write the log in this folder, so nothing was moved."]
            return outcome
        }
        defer { try? log.close() }
        _ = try? log.seekToEnd()

        let total = max(1, groups.reduce(0) { $0 + $1.files.count })
        var done = 0
        for group in groups {
            let folder = root.appendingPathComponent(group.id, isDirectory: true)
            do {
                try fm.createDirectory(at: folder, withIntermediateDirectories: true)
            } catch {
                outcome.failed += group.files.map(\.lastPathComponent)
                done += group.files.count
                continue
            }
            for file in group.files {
                defer {
                    done += 1
                    if done % 50 == 0 { progress(Double(done) / Double(total)) }
                }
                let name = file.lastPathComponent
                // The log is tab-separated, one line per file.
                guard !name.contains("\t") && !name.contains("\n") else { outcome.failed.append(name); continue }
                var target = folder.appendingPathComponent(name)
                var n = 2
                while fm.fileExists(atPath: target.path) {
                    let stem = (name as NSString).deletingPathExtension, ext = (name as NSString).pathExtension
                    target = folder.appendingPathComponent(ext.isEmpty ? "\(stem)_\(n)" : "\(stem)_\(n).\(ext)")
                    n += 1
                }
                do {
                    try fm.moveItem(at: file, to: target)
                    try log.write(contentsOf: Data("\(group.id)\t\(target.lastPathComponent)\t\(name)\n".utf8))
                    outcome.moved += 1
                } catch {
                    outcome.failed.append(name)
                }
            }
        }
        try? log.synchronize()
        return outcome
    }

    /// Puts back every file the log says was moved, newest first, then removes the folders
    /// the sort made if they're empty. The log goes once everything is back.
    static func undo(_ root: URL, progress: @escaping @Sendable (Double) -> Void) -> Outcome {
        let fm = FileManager.default
        var outcome = Outcome()
        let logURL = log(in: root)
        guard let text = try? String(contentsOf: logURL, encoding: .utf8) else {
            outcome.failed = ["There’s no sort to undo in this folder."]
            return outcome
        }
        let lines = text.split(separator: "\n").map(String.init).filter { !$0.hasPrefix("#") }
        var kept: [String] = []
        var folders: Set<String> = []
        for (i, line) in lines.reversed().enumerated() {
            let parts = line.components(separatedBy: "\t")
            guard parts.count == 3 else { continue }
            folders.insert(parts[0])
            let now = root.appendingPathComponent(parts[0]).appendingPathComponent(parts[1])
            let before = root.appendingPathComponent(parts[2])
            if fm.fileExists(atPath: before.path) || (try? fm.moveItem(at: now, to: before)) == nil {
                if fm.fileExists(atPath: now.path) {
                    outcome.failed.append(parts[0] + "/" + parts[1])
                    kept.append(line)
                }
            } else {
                outcome.moved += 1
            }
            if i % 50 == 0 { progress(Double(i) / Double(max(1, lines.count))) }
        }
        // Deepest first, so a study folder goes after its series folders.
        let candidates = folders.flatMap { path -> [String] in
            var out = [path], p = path as NSString
            while p.deletingLastPathComponent != "" { p = p.deletingLastPathComponent as NSString; out.append(p as String) }
            return out
        }
        for path in Set(candidates).sorted(by: { $0.count > $1.count }) {
            let folder = root.appendingPathComponent(path, isDirectory: true)
            let contents = (try? fm.contentsOfDirectory(atPath: folder.path)) ?? ["?"]
            if contents.allSatisfy({ $0 == ".DS_Store" }) { try? fm.removeItem(at: folder) }
        }
        if kept.isEmpty {
            try? fm.removeItem(at: logURL)
        } else {
            let header = text.split(separator: "\n").first.map(String.init) ?? ""
            try? (([header] + kept.reversed()).joined(separator: "\n") + "\n").write(to: logURL, atomically: true, encoding: .utf8)
        }
        return outcome
    }
}

/// The sorter window's state. There's one sorter window, opened from the File menu.
@MainActor
final class Sorter: ObservableObject {
    static let shared = Sorter()

    enum Phase {
        case empty
        case reading(Double)
        case plan(SortPlanner.Plan)
        case moving(Double, undoing: Bool)
        case done(title: String, detail: String, failed: [String])
        case failed(String)
    }

    @Published private(set) var phase = Phase.empty
    @Published private(set) var folder: URL?
    @Published private(set) var canUndo = false
    /// A folder per series number rather than per series name. Remembered.
    @Published var byNumber = UserDefaults.standard.bool(forKey: "sortByNumber") {
        didSet { UserDefaults.standard.set(byNumber, forKey: "sortByNumber") }
    }

    var busy: Bool {
        switch phase {
        case .reading, .moving: return true
        default: return false
        }
    }

    func choose() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        panel.message = "Choose a folder of DICOM files to sort into series folders"
        panel.prompt = "Choose"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        Task { await read(url) }
    }

    func read(_ url: URL) async {
        guard !busy else { return }
        var isFolder: ObjCBool = false
        guard FileManager.default.fileExists(atPath: url.path, isDirectory: &isFolder), isFolder.boolValue else {
            phase = .failed("“\(url.lastPathComponent)” isn’t a folder. Choose the folder that holds the DICOM files.")
            return
        }
        folder = url
        canUndo = SortPlanner.hasLog(url)
        phase = .reading(0)
        let plan = await Task.detached(priority: .userInitiated) {
            SortPlanner.plan(url) { fraction in
                Task { @MainActor [weak self] in
                    if case .reading = self?.phase { self?.phase = .reading(fraction) }
                }
            }
        }.value
        guard folder == url else { return }
        phase = .plan(plan)
    }

    func sort() async {
        guard case .plan(let plan) = phase, !plan.isEmpty else { return }
        let groups = plan.groups(byNumber: byNumber)
        phase = .moving(0, undoing: false)
        let outcome = await Task.detached(priority: .userInitiated) {
            SortPlanner.move(groups, in: plan.root) { fraction in
                Task { @MainActor [weak self] in
                    if case .moving(_, let undoing) = self?.phase { self?.phase = .moving(fraction, undoing: undoing) }
                }
            }
        }.value
        canUndo = SortPlanner.hasLog(plan.root)
        let folders = Series.count(groups.count, "folder")
        phase = .done(title: outcome.moved == 0 ? "Nothing was moved" : "Sorted \(Series.count(outcome.moved, "file")) into \(folders)",
                      detail: "Inside “\(plan.root.lastPathComponent)”. Undo Sort puts them back where they were.",
                      failed: outcome.failed)
    }

    func undo() async {
        guard let folder, !busy else { return }
        phase = .moving(0, undoing: true)
        let outcome = await Task.detached(priority: .userInitiated) {
            SortPlanner.undo(folder) { fraction in
                Task { @MainActor [weak self] in
                    if case .moving(_, let undoing) = self?.phase { self?.phase = .moving(fraction, undoing: undoing) }
                }
            }
        }.value
        canUndo = SortPlanner.hasLog(folder)
        phase = .done(title: "Put back \(Series.count(outcome.moved, "file"))",
                      detail: outcome.failed.isEmpty ? "“\(folder.lastPathComponent)” is as it was before sorting."
                          : "Some files couldn’t go back, because they’re missing or a file with the same name is in the way.",
                      failed: outcome.failed)
    }

    func reset() {
        guard !busy else { return }
        phase = .empty
        folder = nil
        canUndo = false
    }
}

struct SorterView: View {
    @ObservedObject var sorter: Sorter
    @AppStorage("accent", store: Accent.defaults) private var accent = Accent.orange
    @State private var targeted = false

    var body: some View {
        content
            .frame(minWidth: 520, minHeight: 400)
            .overlay {
                if targeted {
                    RoundedRectangle(cornerRadius: 10).strokeBorder(accent.color, lineWidth: 3).padding(6)
                }
            }
            .dropDestination(for: URL.self) { dropped, _ in
                guard !sorter.busy, let url = dropped.first(where: \.isFileURL) else { return false }
                Task { await sorter.read(url) }
                return true
            } isTargeted: { targeted = $0 }
            .navigationTitle(sorter.folder.map { "Sort “\($0.lastPathComponent)”" } ?? "Sort into Series Folders")
            .tint(accent.color)
            .environment(\.accent, accent.color)
    }

    @ViewBuilder private var content: some View {
        switch sorter.phase {
        case .empty:
            message(symbol: "folder.badge.gearshape", title: "Drop a folder of DICOM files here",
                    detail: "Its files are moved into a folder per series name inside it, like T1w_MPR-HCP, or per series number. Moving is only a rename, so it takes no extra space, and you see the plan before anything moves.") {
                Button("Choose Folder…") { sorter.choose() }
            }
        case .reading(let fraction):
            progress(fraction, "Reading the headers in “\(sorter.folder?.lastPathComponent ?? "the folder")”…")
        case .moving(let fraction, let undoing):
            progress(fraction, undoing ? "Putting the files back…" : "Moving the files…")
        case .plan(let plan):
            if plan.isEmpty {
                message(symbol: "questionmark.folder", title: "No DICOM files to sort",
                        detail: plan.notDicom > 0
                            ? "None of the \(Series.count(plan.notDicom, "file")) directly in this folder are DICOM. Files in its subfolders aren’t sorted."
                            : "There are no files directly in this folder. Files in its subfolders aren’t sorted.") {
                    HStack {
                        if sorter.canUndo { Button("Undo Earlier Sort") { Task { await sorter.undo() } } }
                        Button("Choose Another Folder…") { sorter.choose() }
                    }
                }
            } else {
                PlanView(plan: plan, sorter: sorter)
            }
        case .done(let title, let detail, let failed):
            message(symbol: failed.isEmpty ? "checkmark.circle" : "exclamationmark.triangle", title: title, detail: detail) {
                VStack(spacing: 12) {
                    if !failed.isEmpty {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("\(Series.count(failed.count, "file")) weren’t moved:").font(.callout.weight(.medium))
                            ScrollView {
                                Text(failed.joined(separator: "\n"))
                                    .font(.caption.monospaced())
                                    .textSelection(.enabled)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                            }
                            .frame(maxHeight: 90)
                        }
                    }
                    HStack {
                        if let folder = sorter.folder {
                            Button("Show in Finder") { NSWorkspace.shared.activateFileViewerSelecting([folder]) }
                            Button("Open in Viewer") { Inbox.shared.open([folder]) }
                        }
                        if sorter.canUndo { Button("Undo Sort") { Task { await sorter.undo() } } }
                    }
                    Button("Sort Another Folder…") { sorter.choose() }
                        .buttonStyle(.link)
                }
            }
        case .failed(let text):
            message(symbol: "exclamationmark.triangle", title: "Can’t sort that", detail: text) {
                Button("Choose Folder…") { sorter.choose() }
            }
        }
    }

    private func progress(_ fraction: Double, _ label: String) -> some View {
        ProgressView(value: fraction) { Text(label) }
            .frame(maxWidth: 320)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func message<Buttons: View>(symbol: String, title: String, detail: String,
                                        @ViewBuilder buttons: () -> Buttons) -> some View {
        VStack(spacing: 12) {
            Image(systemName: symbol)
                .font(.system(size: 54, weight: .light))
                .foregroundStyle(targeted ? accent.color : .secondary)
                .padding(.bottom, 4)
            Text(title).font(.title3.weight(.medium))
            Text(detail)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            buttons().padding(.top, 6)
        }
        .frame(maxWidth: 400)
        .padding(30)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

/// The folders the sort would make, with what goes in each, and the buttons to go ahead.
struct PlanView: View {
    let plan: SortPlanner.Plan
    @ObservedObject var sorter: Sorter

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(headline).font(.headline)
                    Text("They’ll be moved, not copied, into these \(Series.count(groups.count, "folder")) inside “\(plan.root.lastPathComponent)”:")
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Picker("A folder per", selection: $sorter.byNumber) {
                    Text("Series Name").tag(false)
                    Text("Series Number").tag(true)
                }
                .pickerStyle(.segmented)
                .fixedSize()
                .help("By name, series with the same description share a folder, like a diffusion scan saved as a series per direction. By number, every series gets its own.")
            }
            List(groups) { group in
                HStack(alignment: .firstTextBaseline) {
                    Image(systemName: "folder").foregroundStyle(.secondary)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(group.id).font(.body.monospaced())
                        Text("\(group.title) · \(group.detail)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                    Spacer()
                    Text(group.files.count.formatted()).monospacedDigit().foregroundStyle(.secondary)
                }
            }
            .listStyle(.bordered(alternatesRowBackgrounds: true))
            ForEach(notes, id: \.self) { note in
                Label(note, systemImage: "info.circle").font(.callout).foregroundStyle(.secondary)
            }
            HStack {
                Button("Choose Another Folder…") { sorter.choose() }
                if sorter.canUndo { Button("Undo Earlier Sort") { Task { await sorter.undo() } } }
                Spacer()
                Button("Cancel") { sorter.reset() }
                    .keyboardShortcut(.cancelAction)
                Button("Move Files") { Task { await sorter.sort() } }
                    .keyboardShortcut(.defaultAction)
                    .buttonStyle(.borderedProminent)
            }
        }
        .padding(20)
    }

    private var groups: [SortPlanner.Group] { plan.groups(byNumber: sorter.byNumber) }

    private var headline: String {
        var text = "\(Series.count(plan.fileCount, "DICOM file")) in \(plan.byNumber.count.formatted()) series"
        if plan.studies > 1 { text += " from \(plan.studies.formatted()) studies, each in a folder of its own" }
        return text
    }

    private var notes: [String] {
        var out: [String] = []
        if plan.notDicom > 0 {
            out.append("\(Series.count(plan.notDicom, "file")) that \(plan.notDicom == 1 ? "isn’t" : "aren’t") DICOM will stay where \(plan.notDicom == 1 ? "it is" : "they are").")
        }
        if plan.sortedBefore {
            out.append("This folder was sorted before. Undo Earlier Sort puts those files back first, if you want to start over.")
        }
        return out
    }
}
