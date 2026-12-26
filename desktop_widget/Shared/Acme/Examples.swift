// Examples — the scripts that come with Tagline and Manicule. They're put in your scripts
// folder, to change as you like; see Scripts.prepare.

extension Scripts {
    static let examples = [(name: "todo", text: todo), (name: "outline", text: outline), (name: "changes", text: changes), (name: "table", text: table),
                           (name: "README.md", text: readme)]

    /// What the scripts are, in the folder with them rather than in either app's help, so that
    /// yours can be in it too.
    private static let readme = #"""
    # Scripts

    Run one by its name, in Tagline or in Manicule. Click a line in a list with the right button to go to that place. A project is the git repository you're in, or else just the folder.

    Each script says more about itself in its first lines. This file is yours to change, so add a line here when you write a script of your own.

    ## Lists, each in a window of its own

    - `outline`: this file's headings
    - `todo`: every TODO in the project
    - `changes`: what you've changed in the project since the last git commit

    ## For the text you've selected

    - `|table` lines up the columns of a Markdown table

    """#

    private static let todo = #"""
    #!/bin/sh
    # todo: lists every TODO in this project in a window of its own, +todo. Click one there
    # with the right button to go to it. Run it again to bring the list up to date.
    # The project is the git repository you're in, or else just this folder. Or name a folder,
    # as in: todo ~/repos/thing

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
    # project's folder, as in: changes ~/repos/thing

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
    # was. Select a table and run |table. For every table in a file: tagline read | table | tagline write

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
}
