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
    Other output goes to a window called +Errors.

    CHORDS
    Select with the left button and, before letting go, click the middle to cut or the right to paste. Both, in that order, copies. On a trackpad, tap Option or Command instead.
    Shift with the middle button gives the command what you last selected.

    THE BOX
    Drag the box left of a tag to move a window or column. Click it to make the window bigger, middle click for bigger still, right click for the whole column. It's dark while there are changes to save.

    THE SCROLL BAR
    Left goes back and right goes on, further the lower down you press. Middle goes straight there.

    EDIT
    Sweep one of these with the middle button to run it on this window's text:
    \tEdit ,x/colou?r/c/hue/\tchange every one
    \tEdit ,s/^\\t/    /g\ttabs to spaces
    \tEdit 3,5d\tdelete some lines
    \tEdit u\tundo
    An address by itself goes there with the right button, like :12 or, swept, :/BOX/

    THE KEYBOARD
    Escape selects what you just typed. Command-Return runs the selection or the word at the cursor, and Command-L finds it. Command-F goes to the tag, to type something to find. Command-E starts an Edit there.

    Commands: Copy Cut Del Delcol Delete Dump Edit Exit Font Get Help ID Indent Kill Load Look New Newcol Paste Put Putall Redo Snarf Sort Tab Undo Zerox

    """
}
