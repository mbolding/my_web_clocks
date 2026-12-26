// Examples — the scripts that come with Tagline and Manicule. They're put in your scripts
// folder, to change as you like; see Scripts.prepare. The comment at the top of each is what
// the folder's README.md says about it.

extension Scripts {
    static let examples = [
        (name: "todo", text: todo), (name: "outline", text: outline), (name: "changes", text: changes), (name: "table", text: table),
        (name: "search", text: search), (name: "recent", text: recent), (name: "commits", text: commits), (name: "links", text: links),
        (name: "count", text: count), (name: "toc", text: toc), (name: "wrap", text: wrap), (name: "unwrap", text: unwrap),
        (name: "number", text: number), (name: "cite", text: cite), (name: "today", text: today)
    ]

    private static let todo = #"""
    #!/bin/sh
    # todo: lists every TODO in this project in a window of its own, +todo. Click one there
    # with the right button to go to it. Run it again to bring the list up to date.
    # The project is the git repository you're in, or else just this folder. Or name a folder,
    # as in `todo ~/repos/thing`.

    cd "${1:-.}" || exit
    if top=$(git rev-parse --show-toplevel 2>/dev/null); then
        [ -n "$1" ] || cd "$top" || exit
        list=$(git grep --untracked -nIw TODO)
    else
        list=$(grep -rnIw TODO . | sed 's|^\./||')
    fi

    window=$(tagline open +todo) || exit
    printf '%s\n' "${list:-Nothing to do.}" | tagline write "$window"

    """#

    private static let outline = #"""
    #!/bin/sh
    # outline: lists the headings of the Markdown file you're in, in a window of its own,
    # +outline. Click one there with the right button to go to it. It reads the window, so
    # what you haven't saved counts too. Run it again to bring the list up to date.

    case $samfile in
    '' | */) echo "outline: run it from a file's window, once the file has a name" >&2; exit 1 ;;
    esac
    export name="${samfile##*/}"

    list=$(tagline read | awk '
        # A # in a block of code is not a heading.
        match($0, /^ ? ? ?(```+|~~~+)/) {
            mark = substr($0, 1, RLENGTH); gsub(/ /, "", mark)
            if (fence == "") fence = mark
            else if (index(mark, fence) == 1 && substr($0, RLENGTH + 1) ~ /^[ \t\r]*$/) fence = ""
            next
        }
        fence == "" && /^ ? ? ?##?#?#?#?#?([ \t]|$)/ { sub(/^ +/, ""); print ENVIRON["name"] ":" NR ": " $0 }
    ') || exit

    window=$(tagline open +outline) || exit
    printf '%s\n' "${list:-No headings.}" | tagline write "$window"

    """#

    private static let changes = #"""
    #!/bin/sh
    # changes: lists what you've changed in this project since the last commit, a line for each
    # place, in a window of its own, +changes. Click one there with the right button to go to
    # it. Only what's saved counts. Run it again to bring the list up to date. Or name a
    # project's folder, as in `changes ~/repos/thing`.

    cd "${1:-.}" || exit
    top=$(git rev-parse --show-toplevel) || exit
    cd "$top" || exit
    # Before the first commit there's only the empty tree to compare with.
    last=$(git rev-parse -q --verify HEAD || git hash-object -t tree /dev/null)

    list=$(
        git -c core.quotepath=off diff --unified=0 --no-color --no-ext-diff --no-textconv \
            --no-renames --no-prefix "$last" | awk '
            # The lines of a change, counted off so that none passes for a header.
            left > 0 {
                left--
                if (/^\+/ && !shown) { print place substr($0, 2); shown = 1 }
                next
            }
            /^--- / { old = substr($0, 5); sub(/\t$/, "", old) }
            /^\+\+\+ / {
                file = substr($0, 5); sub(/\t$/, "", file)
                gone = file == "/dev/null"
                if (gone) print old ": deleted"
            }
            /^Binary files / { print }
            /^@@ / {
                split(substr($2, 2), was, ","); split(substr($3, 2), now, ",")
                out = was[2] == "" ? 1 : was[2]; new = now[2] == "" ? 1 : now[2]
                left = out + new
                line = now[1] > 0 ? now[1] : 1
                place = file ":" line ": "
                shown = gone
                if (new == 0 && !gone) { print place "(" out (out == 1 ? " line" : " lines") " taken out)"; shown = 1 }
            }'
        git -c core.quotepath=off ls-files --others --exclude-standard | sed 's/$/: new file/'
    )

    window=$(tagline open +changes) || exit
    printf '%s\n' "${list:-Nothing has changed.}" | tagline write "$window"

    """#

    private static let table = #"""
    #!/usr/bin/perl
    # table: lines up the columns of a Markdown table, and passes any other text through as it
    # was. Select a table and run `|table`. For every table in a file, run
    # `tagline read | table | tagline write`.

    use strict;
    use warnings;
    use open qw(:std :encoding(UTF-8));

    # How wide text looks: Chinese, Japanese and most emoji take two places, accents none.
    sub width {
        my ($text) = @_;
        my $wide = () = $text =~ /[\p{East_Asian_Width=Wide}\p{East_Asian_Width=Fullwidth}]/g;
        my $none = () = $text =~ /[\p{Mn}\p{Me}\x{200B}-\x{200D}]/g;
        return length($text) + $wide - $none;
    }

    # A row's cells. A pipe with a backslash before it is part of a cell.
    sub cells {
        my ($row) = @_;
        $row =~ s/^\s*\|?//;
        $row =~ s/(?<!\\)\|\s*$//;
        return map { s/^\s+|\s+$//gr } split /(?<!\\)\|/, $row, -1;
    }

    sub pad {
        my ($text, $width, $side) = @_;
        my $room = $width - width($text);
        my $before = $side eq 'right' ? $room : $side eq 'center' ? int($room / 2) : 0;
        return ' ' x $before . $text . ' ' x ($room - $before);
    }

    # Prints rows lined up, if the second is the rule that makes them a table.
    sub show {
        my @rows = @_;
        my @rule = @rows > 1 ? cells($rows[1]) : ();
        if (!@rule || $rows[1] !~ /-/ || grep { !/^:?-+:?$/ } @rule) { print @rows; return }

        my ($indent) = $rows[0] =~ /^(\s*)/;
        my @table = map { [cells($_)] } @rows;
        my @side = map { /^:.*:$/ ? 'center' : /:$/ ? 'right' : 'left' } @rule;
        my @width;
        for my $row (0 .. $#table) {
            next if $row == 1;
            for my $column (0 .. $#{ $table[$row] }) {
                my $width = width($table[$row][$column]);
                $width[$column] = $width if $width > ($width[$column] // 3);
                $width[$column] //= 3;
            }
        }
        for my $row (0 .. $#table) {
            my ($end) = $rows[$row] =~ /(\r?\n?)\z/;
            my @out = map {
                my $cell = $table[$row][$_] // '';
                if ($row == 1) {
                    my ($left, $right) = ($cell =~ /^:/ ? ':' : '', $cell =~ /:$/ ? ':' : '');
                    $left . '-' x ($width[$_] - length("$left$right")) . $right;
                } else {
                    pad($cell, $width[$_], $side[$_] // 'left');
                }
            } 0 .. $#width;
            print $indent, '| ', join(' | ', @out), ' |', $end;
        }
    }

    my (@rows, $fence);
    while (my $line = <STDIN>) {
        # Leaves blocks of code alone.
        if ($line =~ /^ {0,3}(`{3,}|~{3,})/) {
            my $mark = $1;
            if (!defined $fence) { $fence = $mark }
            elsif (index($mark, $fence) == 0) { undef $fence }
        } elsif (!defined $fence && $line =~ /(?<!\\)\|/) {
            push @rows, $line;
            next;
        }
        show(@rows);
        @rows = ();
        print $line;
    }
    show(@rows);

    """#

    private static let search = #"""
    #!/bin/sh
    # search: lists every line in your project that has some text in it, in a window of its own,
    # +search. Click one there with the right button to go to it. Capitals don't matter. Say
    # what to look for, as in `search fish coins`, or select it and run `>search`.

    [ $# -gt 0 ] || set -- "$(head -n 1)"
    [ -n "$*" ] || { echo "search: for what?" >&2; exit 1; }
    # The app may not say what language you use, and without that an É isn't an é.
    export LC_ALL="${LC_ALL:-${LANG:-en_US.UTF-8}}"
    # Long lines are cut short, but not in the middle of a character.
    short() { perl -CSD -pe 's/^(.{300}).+/$1/'; }

    if top=$(git rev-parse --show-toplevel 2>/dev/null); then
        cd "$top" || exit
        list=$(git grep --untracked -nIiF -e "$*" | head -n 2000 | short)
    else
        list=$(grep -rnIiF -e "$*" . | sed 's|^\./||' | head -n 2000 | short)
    fi

    window=$(tagline open +search) || exit
    printf '%s\n' "${list:-Nothing has \"$*\" in it.}" | tagline write "$window"

    """#

    private static let recent = #"""
    #!/bin/sh
    # recent: lists the 20 files in your project that changed last, newest first, in a window of
    # its own, +recent. Click one there with the right button to open it. For more of them, say
    # how many, as in `recent 50`.

    if top=$(git rev-parse --show-toplevel 2>/dev/null); then
        cd "$top" || exit
        files() { git ls-files -z --cached --others --exclude-standard; }
    else
        files() { find . -name '.?*' -prune -o -type f -print0; }
    fi

    list=$(files | perl -0 -MPOSIX=strftime -e '
        my $most = shift;
        my %when;
        while (<STDIN>) { chomp; s|^\./||; my @about = lstat or next; $when{$_} = $about[9] }
        for ((sort { $when{$b} <=> $when{$a} || $a cmp $b } keys %when)[0 .. $most - 1]) {
            last unless defined;
            print "$_\t", strftime("%Y-%m-%d %H:%M", localtime $when{$_}), "\n";
        }' "${1:-20}")

    window=$(tagline open +recent) || exit
    printf '%s\n' "${list:-No files here.}" | tagline write "$window"

    """#

    private static let commits = #"""
    #!/bin/sh
    # commits: lists the git commits that changed the file you're in, newest first, in a window
    # of its own, +commits. Each line there is a command: drag the middle button across it to
    # see what that commit did.

    case $samfile in
    '' | */) echo "commits: run it from a file's window, once the file has a name" >&2; exit 1 ;;
    esac

    list=$(git log --follow --date=short --format='git show %h # %ad %s' -- "$samfile") || exit

    window=$(tagline open +commits) || exit
    printf '%s\n' "${list:-No commits have this file yet.}" | tagline write "$window"

    """#

    private static let links = #"""
    #!/usr/bin/perl
    # links: checks the links in the Markdown file you're in, and lists the ones that go to a
    # file or a heading that isn't there, in a window of its own, +links. Click one there with
    # the right button to go to it. Links to web sites aren't checked, so nothing goes online.

    use strict;
    use warnings;
    use open qw(:std :encoding(UTF-8));
    use Encode qw(decode encode);

    my $file = decode('UTF-8', $ENV{samfile} // '');
    die "links: run it from a file's window, once the file has a name\n" if $file eq '' || $file =~ m{/$};
    my ($folder, $name) = $file =~ m{^(.*/)([^/]*)$};

    # The lines of a text with its code blanked out, since nothing in code is a link.
    sub prose {
        my ($fence, @lines);
        for my $line (@_) {
            $line =~ s/\r?\n\z//;
            if ($line =~ /^ {0,3}(`{3,}|~{3,})/) {
                if (!defined $fence) { $fence = $1 }
                elsif (index($1, $fence) == 0) { undef $fence }
                $line = '';
            }
            push @lines, defined $fence ? '' : $line;
        }
        return @lines;
    }

    # The names its headings go by, the way GitHub makes them, and any written out in HTML.
    sub names {
        my (%names, %seen);
        my $above = '';
        for (@_) {
            $names{lc $1} = 1 while /<[^>]*\b(?:id|name)\s*=\s*["']([^"']+)["']/g;
            # A line of = or - makes a heading of the one above it.
            my $title = /^ {0,3}#{1,6}\s+(.*)$/ ? lc $1 : /^ {0,3}(?:=+|-+)\s*$/ ? lc $above =~ s/^\s+//r : '';
            $above = $_;
            next if $title eq '';
            $title =~ s/\s+#*\s*$//;
            $title =~ s/!?\[([^\]]*)\]\([^)]*\)/$1/g;
            $title =~ s/[^\w\- ]//g;
            $title =~ s/ /-/g;
            my $again = $seen{$title}++;
            $names{$again ? "$title-$again" : $title} = 1;
        }
        return \%names;
    }

    open my $text, '-|', 'tagline', 'read' or die "links: $!\n";
    my @lines = prose(<$text>);
    close $text or exit 1;
    my %known = ($file => names(@lines));

    # What's wrong with a link, or nothing.
    sub wrong {
        my ($to, $note) = @_;
        return if $to =~ m{^(?:[A-Za-z][A-Za-z0-9+.-]+:|//)} || $to eq '';
        my ($path, $heading) = $to =~ /^([^#]*)(?:#(.*))?$/;
        $path =~ s/\?.*// unless $note;
        for ($path, $heading // ()) { $_ = decode('UTF-8', encode('UTF-8', $_) =~ s/%([0-9A-Fa-f]{2})/chr hex $1/ger) }
        my $target = $path eq '' ? $file : $path =~ m{^~/} ? $ENV{HOME} . substr($path, 1) : $path =~ m{^/} ? $path : $folder . $path;
        if ($path ne '') {
            my $there = -e encode('UTF-8', $target);
            # A note can leave off its .md.
            if ($note && !$there) { $target .= '.md'; $there = -e encode('UTF-8', $target) }
            return "no file $path" if !$there;
        }
        return if !defined $heading || $heading eq '';
        if (!$known{$target}) {
            return unless $target =~ /\.(?:md|markdown)$/i && open my $in, '<', encode('UTF-8', $target);
            $known{$target} = names(prose(<$in>));
        }
        my $wanted = lc $heading;
        if ($note) { $wanted =~ s/[^\w\- ]//g; $wanted =~ s/ /-/g }
        return $known{$target}{$wanted} ? () : "no heading #$heading" . ($path eq '' ? '' : " in $path");
    }

    my @list;
    for my $number (1 .. @lines) {
        my $line = $lines[$number - 1];
        $line =~ s/(`+)(?!`).*?(?<!`)\1(?!`)//g;
        my @found;
        push @found, [$1, 1] while $line =~ /\[\[([^\]|]+)(?:\|[^\]]*)?\]\]/g;
        push @found, [$1 // $2, 0] while $line =~ /\]\(\s*(?:<([^>]*)>|((?:[^()\s]|\([^()\s]*\))*))[^()]*(?:\([^()]*\))?\s*\)/g;
        push @found, [$1 // $2, 0] if $line =~ /^ {0,3}\[[^\]^][^\]]*\]:\s*(?:<([^>]*)>|(\S+))/;
        for (@found) {
            my ($problem) = wrong(@$_);
            push @list, "$name:$number: $problem\n" if defined $problem;
        }
    }

    open my $open, '-|', 'tagline', 'open', '+links' or die "links: $!\n";
    chomp(my $window = <$open> // '');
    close $open or exit 1;
    open my $out, '|-', 'tagline', 'write', $window or die "links: $!\n";
    print $out @list ? @list : "Every link goes somewhere.\n";
    close $out or exit 1;

    """#

    private static let count = #"""
    #!/usr/bin/perl
    # count: counts the words in the window you're in, with the time they take to read, and then
    # the words under each heading. For just a part of it, select that and run `>count`.

    use strict;
    use warnings;
    use open qw(:std :encoding(UTF-8));

    my @lines = -t STDIN ? () : <STDIN>;
    if (!@lines) {
        open my $text, '-|', 'tagline', 'read' or die "count: $!\n";
        @lines = <$text>;
        close $text or exit 1;
    }

    # Marks standing alone, such as a # or a table's pipes, aren't words.
    sub words { return scalar grep { /\w/ } split ' ', $_[0] }

    my ($words, $characters, @parts, $fence) = (0, 0);
    for my $line (@lines) {
        my $count = words($line);
        $words += $count;
        $characters += length($line =~ s/\r?\n\z//r);
        if ($line =~ /^ {0,3}(`{3,}|~{3,})/) {
            if (!defined $fence) { $fence = $1 }
            elsif (index($1, $fence) == 0) { undef $fence }
        } elsif (!defined $fence && $line =~ /^ {0,3}(#{1,6}\s.*?)\s*$/) {
            push @parts, [$1, 0];
        }
        $parts[-1][1] += $count if @parts;
    }

    # At 230 words a minute, about usual for reading to yourself.
    my $minutes = int($words / 230 + 0.5) || 1;
    printf "%d words, %d characters, about %d minute%s to read\n", $words, $characters, $minutes, $minutes == 1 ? '' : 's';
    printf "%6d  %s\n", $_->[1], $_->[0] for @parts;

    """#

    private static let toc = #"""
    #!/usr/bin/perl
    # toc: writes a table of contents from the headings of the Markdown file you're in, as a
    # list of links. Put the cursor where you want it and run `<toc`. A single title at the
    # top is left out.

    use strict;
    use warnings;
    use open qw(:std :encoding(UTF-8));

    open my $text, '-|', 'tagline', 'read' or die "toc: $!\n";
    my (@headings, %seen, $fence);
    while (<$text>) {
        s/\r?\n\z//;
        if (/^ {0,3}(`{3,}|~{3,})/) {
            if (!defined $fence) { $fence = $1 }
            elsif (index($1, $fence) == 0) { undef $fence }
        } elsif (!defined $fence && /^ {0,3}(#{1,6})\s+(.*)$/) {
            my ($level, $title) = (length $1, $2);
            $title =~ s/(?:^|\s+)#*\s*$//;
            # A link inside a link wouldn't work, so only its words are kept.
            $title =~ s/!?\[([^\]]*)\]\([^)]*\)/$1/g;
            next if $title eq '';
            # The name a heading goes by, the way GitHub makes it.
            my $name = lc $title;
            $name =~ s/[^\w\- ]//g;
            $name =~ s/ /-/g;
            my $again = $seen{$name}++;
            push @headings, [$level, $title, $again ? "$name-$again" : $name];
        }
    }
    close $text or exit 1;

    my $titles = grep { $_->[0] == 1 } @headings;
    shift @headings if $titles == 1 && @headings > 1 && $headings[0][0] == 1;
    die "toc: there are no headings\n" if !@headings;

    # Set in by the headings it's under, since a list that skips a step turns into code.
    my @above;
    for (@headings) {
        pop @above while @above && $above[-1] >= $_->[0];
        print '  ' x @above, "- [$_->[1]](#$_->[2])\n";
        push @above, $_->[0];
    }

    """#

    private static let wrap = #"""
    #!/usr/bin/perl
    # wrap: breaks paragraphs into lines of up to 72 characters. Select them and run `|wrap`, or
    # say another length, as in `|wrap 60`. It leaves everything else in Markdown alone: lists,
    # headings, tables, quotes and code.

    use strict;
    use warnings;
    use open qw(:std :encoding(UTF-8));

    # With 0, as unwrap asks for, a paragraph becomes one line.
    my $most = @ARGV ? $ARGV[0] : 72;
    die "wrap: $most isn't a length\n" if $most !~ /^\d+$/;

    # A paragraph's lines, filled again.
    sub fill {
        my $text = join ' ', map { s/^\s+|\s+$//gr } @_;
        # Links and code stay whole, or a click wouldn't find all of them.
        $text =~ s{(`+)(?!`).*?(?<!`)\1(?!`)|!?\[[^\]]*\](?:\([^)]*\))?|\[\[[^\]]*\]\]}{ $& =~ s/ /\0/gr }ge;
        my @lines = ('');
        for my $word (split / +/, $text) {
            my $longer = $lines[-1] eq '' ? $word : "$lines[-1] $word";
            # At the start of a line these would turn into a list, a heading or a quote.
            my $means = $word =~ /^(?:[-+*]|\d+[.)]|#+|>.*|=+|-+|~~~.*|```.*)$/;
            if ($most == 0 || $lines[-1] eq '' || length $longer <= $most || $means) { $lines[-1] = $longer }
            else { push @lines, $word }
        }
        return map { tr/\0/ /r } @lines;
    }

    my (@paragraph, $fence, $other);
    my $end = '';

    sub finish {
        return unless @paragraph;
        print join("\n", fill(@paragraph)), $end;
        @paragraph = ();
    }

    while (my $line = <STDIN>) {
        if ($line =~ /^ {0,3}(`{3,}|~{3,})/) {
            my $mark = $1;
            finish();
            if (!defined $fence) { $fence = $mark }
            elsif (index($mark, $fence) == 0) { undef $fence }
            print $line;
        } elsif (defined $fence) {
            print $line;
        } elsif ($line =~ /^\s*$/) {
            finish();
            $other = 0;
            print $line;
        } elsif (@paragraph && $line =~ /^ {0,3}(?:=+|-+)\s*$/) {
            # The line under a heading.
            print @paragraph, $line;
            @paragraph = ();
        } elsif ($other || $line =~ /^(?:\s|[-+*]\s|\d+[.)]\s|#{1,6}\s|>|<|\||\[[^\]]+\]:|(?:[-*_]\s*){3,}$)/ || $line =~ /(?<!\\)\|/) {
            # Whatever this is goes on until a blank line, except a heading.
            finish();
            $other = $line !~ /^#/;
            print $line;
        } else {
            ($end) = $line =~ /(\r?\n?)\z/;
            # Two spaces or a backslash at the end of a line break it there on purpose.
            my ($break) = $line =~ /(  +|\\)\r?\n\z/;
            push @paragraph, $line;
            if ($break) {
                my $last = $end;
                $paragraph[-1] =~ s/(?:  +|\\)\r?\n\z//;
                $end = ($break eq '\\' ? '\\' : '  ') . $last;
                finish();
            }
        }
    }
    finish();

    """#

    private static let unwrap = #"""
    #!/bin/sh
    # unwrap: joins the lines of each paragraph into one, the opposite of `wrap`. Select the
    # paragraphs and run `|unwrap`.

    exec "${0%/*}/wrap" 0

    """#

    private static let number = #"""
    #!/usr/bin/perl
    # number: numbers a list again from 1 after you've moved things around in it, with any lists
    # inside it. Select the list and run `|number`. To start from another number, say so, as in
    # `|number 5`.

    use strict;
    use warnings;
    use open qw(:std :encoding(UTF-8));

    my $first = @ARGV ? $ARGV[0] : 1;
    die "number: $first isn't a number\n" if $first !~ /^\d+$/;
    # For each list a line is in, by how far in it is: the next number, where its text starts,
    # and how far that moved when 9 became 10, say, since what's under an item moves with it.
    my (@depths, %next, %text, %moved, $fence, $blank);

    while (my $line = <STDIN>) {
        if ($line =~ /^\s*$/) { $blank = 1; print $line; next }
        my $depth = length(($line =~ /^(\s*)/)[0] =~ s/\t/    /gr);
        if ($line =~ /^\s*(`{3,}|~{3,})/) {
            my $mark = $1;
            if (!defined $fence) { $fence = $mark }
            elsif (index($mark, $fence) == 0) { undef $fence }
        } elsif (!defined $fence && $line =~ /^(\s*)(?:(\d+)([.)])|[-+*])(\s+)(.*)$/s) {
            my ($indent, $number, $mark, $gap, $rest) = ($1, $2, $3, $4, $5);
            # Back out of a list, the ones inside it are over.
            while (@depths && $depths[-1] > $depth) { delete $next{ pop @depths } }
            push @depths, $depth if !@depths || $depths[-1] < $depth;
            $text{$depth} = $depth + length($number // '') + 1 + length $gap;
            $moved{$depth} = 0;
            if (defined $number) {
                $next{$depth} //= $depth == $depths[0] ? $first : 1;
                my $new = $next{$depth}++;
                $moved{$depth} = length($new) - length $number;
                $line = $indent . $new . $mark . $gap . $rest;
            } else {
                delete $next{$depth};
            }
        } elsif (!defined $fence && $line =~ /^\S/ && ($blank || $line =~ /^#/)) {
            # Text at the edge ends the list, so what's after it is another.
            @depths = ();
            %next = ();
        }
        my $by = 0;
        $by += $moved{$_} for grep { $text{$_} <= $depth } @depths;
        if ($by > 0) { $line = ' ' x $by . $line } elsif ($by < 0) { my $less = -$by; $line =~ s/^ {0,$less}// }
        $blank = 0;
        print $line;
    }

    """#

    private static let cite = #"""
    #!/usr/bin/perl
    # cite: turns a DOI or a PubMed number into a reference in APA style. Select it, or a link to
    # it, and run `|cite`, or say it, as in `cite 10.1038/nature14539` or `cite 26017442`. It
    # needs the internet: a DOI goes to doi.org and a PubMed number to the National Library of
    # Medicine (pmc.ncbi.nlm.nih.gov), and that's all it sends. Check the details, which are the
    # publisher's. For a DOI in another style, change apa in the script to nature or the like.

    use strict;
    use warnings;
    use open qw(:std :encoding(UTF-8));

    my $style = 'apa';

    my $text = @ARGV ? "@ARGV\n" : join '', <STDIN>;
    my ($end) = $text =~ /(\n?)\z/;
    # In a link, some characters are written as numbers.
    $text =~ s/%([0-7][0-9A-Fa-f])/chr hex $1/ge if $text =~ m{doi\.org/}i;

    # It goes on until a space or a quote, or a bracket closes that opened before it.
    my ($doi) = $text =~ m{(10\.\d{4,9}/[^\s"]+)};
    if (defined $doi) {
        my ($kept, $open) = ('', 0);
        for my $letter (split //, $doi) {
            $open++ if $letter =~ /[(<\[]/;
            last if $letter =~ /[)>\]]/ && --$open < 0;
            $kept .= $letter;
        }
        # A full stop after it belongs to the sentence it was in.
        ($doi = $kept) =~ s/[.,;:']+$//;
    }
    # A PubMed number has to be all there is, since any number could be one.
    my ($pubmed) = $text =~ m{^\s*(?:PMID:?\s*|https?://pubmed\.ncbi\.nlm\.nih\.gov/)?(\d{1,8})/?\s*$}i;
    die "cite: there's no DOI or PubMed number there, such as 10.1038/nature14539 or 26017442\n" if !defined $doi && !defined $pubmed;

    my ($from, @ask) = ('PubMed', "https://pmc.ncbi.nlm.nih.gov/api/ctxp/v1/pubmed/?format=citation&id=" . ($pubmed // ''));
    if (defined $doi) {
        my $address = $doi =~ s{([^A-Za-z0-9./()_;:-])}{ my $c = $1; utf8::encode($c); join '', map { sprintf '%%%02X', ord } split //, $c }ger;
        ($from, @ask) = ('doi.org', '-H', "Accept: text/x-bibliography; style=$style", "https://doi.org/$address");
    }
    open my $answer, '-|', 'curl', '-sSfL', '--max-time', '20', @ask or die "cite: $!\n";
    my $reference = join '', <$answer>;
    close $answer;
    my $failed = $?;
    # PubMed's comes in several styles, each with a name.
    if (!defined $doi) {
        ($reference) = $reference =~ /"apa":\s*\{[^{}]*?"format":\s*"((?:[^"\\]|\\.)*)"/;
        ($reference //= '') =~ s/\\u([0-9A-Fa-f]{4})|\\(.)/defined $1 ? chr hex $1 : $2/ge;
    }
    # Some titles have a web page's marks in them.
    my %means = (amp => '&', lt => '<', gt => '>', quot => '"', nbsp => ' ');
    $reference =~ s{</?(?:i|b|em|strong|sub|sup|scp|span)\b[^>]*>}{}gi;
    $reference =~ s/&(?:#(\d+)|(amp|lt|gt|quot|nbsp));/defined $1 ? chr $1 : $means{$2}/ge;
    $reference =~ s/^\s+|\s+$//g;
    die "cite: $from gave nothing for " . ($doi // $pubmed) . "\n" if $failed || $reference eq '';
    print $reference, $end;

    """#

    private static let today = #"""
    #!/bin/sh
    # today: opens today's note, a Markdown file named for the date, and makes it if it isn't
    # there yet. The notes go in a folder called Notes in your home folder. To keep them
    # somewhere else, change the folder near the top of the script.

    notes=~/Notes

    note=$notes/$(date +%Y-%m-%d).md
    mkdir -p "$notes" || exit
    [ -e "$note" ] || date '+# %A, %B %e, %Y' | tr -s ' ' > "$note" || exit
    tagline open "$note" > /dev/null

    """#
}
