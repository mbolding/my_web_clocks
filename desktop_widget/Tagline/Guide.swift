// Guide — the text of Help, which also opens the first time. It's a window like any other,
// so its examples can be clicked.

enum Guide {
    static let text = """
    Tagline is an editor after Acme, from Plan 9. All of it is text, and any text can be a command.

    THE MOUSE
    Left selects. Middle runs what it's on. Right finds it.
    On a trackpad, hold Option for middle, and use two fingers or hold Command for right.
    Click a word, or sweep across several. The sweep shows red to run and green to find.

    Run these with the middle button:
    \tdate
    \tls -l
    \tNew
    Find these with the right button:
    \t~/
    \t/etc/hosts:1
    \thttps://9p.io/sys/doc/acme/acme.html
    \tsweep

    TAGS
    The blue line over each window is its tag: the name, then commands that suit it, then a bar. Write what you like after the bar, and run it from there. To rename a window, edit its name. Put saves, Del closes, Get reads the file or folder again.

    WITH THE SELECTION
    Put one of these in front of a command:
    \t|sort\t\tpipe the selection through it
    \t<date\treplace the selection with what it writes
    \t>wc\t\tsend the selection to it
    Other output goes to a window called +Errors. The right of the top line says how the last command went, and that it wrote nothing if so.

    CHORDS
    Select with the left button and, before letting go, click the middle to cut or the right to paste. Both, in that order, copies. On a trackpad, tap Option or Command instead.
    Shift with the middle button gives the command what you last selected.

    THE BOX
    Drag the box left of a tag to move a window or column. Click it to make the window bigger, middle click for bigger still, right click for the whole column. It's dark while there are changes to save.

    THE SCROLL BAR
    Left goes back and right goes on, further the lower down you press. Middle goes straight there.

    EDIT
    Edit changes text by pattern, in the language of the sam editor. It's where, then what: 3,5d is lines 3 to 5, delete. With no where, it works on the selection.
    Write one of these in a window's tag and sweep it with the middle button. Swept in the window itself, or here in the guide, it changes that text, the example too. Everything one Edit does undoes together, so try things and Undo.

    Where:
    \tEdit 5\t\tgo to line 5
    \tEdit 3,5d\t\tdelete lines 3 to 5
    \tEdit 3,$d\t\tfrom line 3 to the end
    \tEdit ,d\t\ta comma by itself is the whole text
    \tEdit /cat/d\tthe next cat; ?cat? is the one before
    \tEdit /start/;/stop/d\t\tfrom start to the stop after it
    \tEdit /cat/+1d\tthe line after the next cat; -1 is the one before
    An address goes there with the right button too, like :12 or, swept, :/BOX/

    What:
    \tEdit s/cat/dog/\t\t\t\tswap the first cat in the selection for a dog
    \tEdit ,s/cat/dog/g\t\t\tevery cat in the text
    \tEdit ,s/(\\w+), (\\w+)/\\2 \\1/g\tLovelace, Ada to Ada Lovelace
    \tEdit c/new words/\t\t\tchange the selection to this
    \tEdit 1i/Title\\n/\t\t\t\tinsert before line 1
    \tEdit $a/The end\\n/\t\t\tadd after the last line
    \tEdit 3m0\t\t\t\t\tmove line 3 to the top
    \tEdit 3t3\t\t\t\t\tcopy line 3 below itself
    In a replacement, & is what was found, \\1 is the first part in brackets, and \\n and \\t are a new line and a tab. Any other mark can stand in for the slashes, as in Edit ,s|/usr/|/opt/|g

    Over and over, which is the best of it. x finds every match and runs a command on each. By itself it takes every line. g goes on only if the piece has a match, and v only if it hasn't:
    \tEdit ,x/colou?r/c/hue/\t\tchange every one
    \tEdit ,x g/TODO/d\t\t\tdelete lines with TODO in them
    \tEdit ,x v/\\S/d\t\t\t\tdelete blank lines
    \tEdit ,x s/^/> /\t\t\t\tquote every line
    \tEdit ,x g/^#/ s/cat/dog/g\tonly in lines that start with #
    \tEdit ,y/"[^"]*"/ s/cat/dog/g\ty works between matches: cats not in quotes
    Read it from left to right: each step narrows down what the last one found. For several commands on the same piece, put something like this in the tag and sweep all of it:
    \tEdit ,x g/cat/ {
    \t\ts/cat/dog/
    \t\ts/sat/ran/
    \t}

    With the shell, and to look without changing anything:
    \tEdit ,|sort\t\t\tsort all the lines
    \tEdit 3,9|sort\t\tor only some
    \tEdit ,>wc -l\t\tcount them
    \tEdit ,x g/TODO/p\tprint lines with TODO in +Errors
    \tEdit ,x/TODO/=\tlist where they are, to open with the right button
    \tEdit u\t\t\tundo

    Patterns are the Mac's own regular expressions: . is any character but a new line, \\w a letter or digit, \\d a digit, \\S anything but a space, and ^ and $ the ends of a line. Start one with (?i) to ignore capitals.

    WORDS OF YOUR OWN
    Run Words for a file of commands you make up, one to a line, as word = what it does. A link opens, and anything else runs, as a command here or in the shell. Put saves them, and they work at once.
    Where a word has $* in it, that's what you write after it or, if you write nothing, the selected text. So select something, then run g to search for it. These are there to begin with:
    \tg plan 9\t\tsearch Google
    \tw Rob Pike\tlook it up in Wikipedia
    \tmap coffee\tfind it in Maps
    \thn\t\t\tHacker News
    \ttea\t\t\tfour minutes, then a bell
    \twifi\t\t\tthe Mac's Wi-Fi settings
    Sweep all of g plan 9, not just the g. In a win window, run them from its tag, since what's in the window goes to its shell.

    SCRIPTS
    A script is a file of shell commands, and one that Tagline runs can work its windows. Run this in any folder for a list of its TODOs in a window of their own, and go to one with the right button:
    \ttodo
    Three more come with it. outline lists the headings of a Markdown file, from its own window. changes lists what you've changed in a project since its last git commit. |table lines up a Markdown table you've selected:
    \toutline
    \tchanges
    \t|table
    Run Scripts for the folder it's in. To add one of your own, run New hello from that window's tag, write it with #!/bin/sh as the first line, and Put. Then hello runs it, from any window.
    What a script says to Tagline is one command, which you can try from here too:
    \ttagline list\t\t\tevery window, with its number
    \ttagline open notes.txt\topen a file, or a new window, and print its number
    \ttagline read 3\t\t\tprint the text of window 3
    \tdate | tagline write 3\treplace the text of window 3
    \tdate | tagline add 3\t\tadd to the end of it
    \ttagline run 3 Put\t\trun one of Tagline's commands there; Edit is the useful one
    Leave out the number for the window the script was run from. So this one line is a script that sorts it:
    \ttagline read | sort | tagline write
    Undo takes back what a script did to a window, one tagline command at a time.

    SUMS AND TIMERS
    Run a sum for its answer. It can have + - * / % ^, brackets, pi, e, sqrt, sin, cos, tan, ln, log and abs:
    \t2+2*3
    \tsqrt(2)*10^3
    Timers and alarms ring and say so in +Errors. They go when you quit:
    \tTimer 5\t\t\tfive minutes; 90s, 1.5h and 4:30 work too
    \tTimer 12 pasta\t\twith a name
    \tAlarm 6:30pm\t\tor 18:30
    \tTimer\t\t\tlist them
    \tTimer stop\t\tforget them all

    THE KEYBOARD
    Escape selects what you just typed. Command-Return runs the selection or the word at the cursor, and Command-L finds it. Command-F goes to the tag, to type something to find. Command-E starts an Edit there.

    A SHELL IN A WINDOW
    Run win for a shell that stays open in a window of its own. Type after its prompt and press Return.
    Any text in that window, or its tag, runs in the same shell: sweep an old command to run it again. The right button opens the names it prints. The window's name follows the folder you cd to.
    Tab finishes the name of a file, folder or command as you type it, or lists what it could be. It doesn't know your aliases or a command's options. In a program such as python3, Tab is just a tab.
    Control-C stops what's running, and Control-D ends its input. Passwords aren't shown or kept.
    \twin\t\t\ta shell in this window's folder
    \twin python3\tanother program to type to
    There's no cursor to move, so vim, top and the like won't work. Quitting ends the shell but keeps the text; run win in that window to start again.

    COMMANDS
    A plain click only puts the cursor in a command. Run it with the middle button, or Option and a click.

    In the top line, for everything:
    Newcol: adds a column.
    win: opens a shell in a window, as above, in the folder of the window you last used.
    Kill: stops the commands that are running, or just those you name after it.
    Putall: saves every file that has changes.
    Dump: writes the whole desk to a file, ~/tagline.dump unless you name one. Load brings it back.
    Words: opens the file of your own commands, as above. Scripts opens the folder of your scripts.
    Help: opens this guide, or goes to the top of it.
    Exit: quits. Your windows and unsaved text come back next time.

    Over a column:
    New: opens an empty window, or the files you name after it.
    Cut, Paste, Snarf: cut, paste or copy, in the window you last used. Snarf is Acme's word for copy.
    Sort: puts the column's windows in order of name.
    Zerox: opens a second window on the same text.
    Delcol: closes the column and its windows.

    Over a window:
    Del: closes it, after a warning if it has changes. Delete closes it without one.
    Undo, Redo: there when there's something to undo or redo.
    Put: saves it, or a copy under the name after it. There when it has changes.
    Get: reads the file or folder again.
    Look: finds the next place the selected text appears, or the text after it.

    To type anywhere:
    Edit: changes text by pattern, as above.
    Font: switches between proportional and fixed width.
    Tab 8: sets how wide a tab is.
    Indent on, Indent off: whether a new line starts under the last one.
    ID: shows the window's number, which commands get as $winid.

    Timer 5, Alarm 6:30: ring later, as above.
    Mail ann@example.com lunch: starts an email about lunch, for you to finish and send. A word of yours that's a mailto: link works as the name.
    Share: offers the Mac's share menu for the selected text, or the whole window.

    Local: runs what follows it outside a win window's shell.

    Anything else runs in the shell.

    """
}
