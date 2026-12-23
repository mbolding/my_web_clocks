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

    A SHELL IN A WINDOW
    Run win for a shell that stays open in a window of its own. Type after its prompt and press Return.
    Any text in that window, or its tag, runs in the same shell: sweep an old command to run it again. The right button opens the names it prints. The window's name follows the folder you cd to.
    Control-C stops what's running, and Control-D ends its input. Passwords aren't shown or kept.
    \twin\ta shell in this window's folder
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

    Local: runs what follows it outside a win window's shell.

    Anything else runs in the shell.

    """
}
