# Manicule Help

Type as in any editor. The rest is here if you want it: commands are just text, and a click runs them.

This guide is a document like any other, so you can try its examples on it. **Help** puts it back as it was.

- [The mouse](#the-mouse)
- [The tag line](#the-tag-line)
- [Edit](#edit), for changing text by pattern
- [The shell](#the-shell)
- [Sums and your own words](#sums-and-your-own-words)
- [Scripts](#scripts)
- [Keys](#keys)

## The mouse

- **Middle button**, or **Option-click**: runs a command. In a document that means one written as code, like `date`. Click inside a selection to run all of it, or drag the middle button over any text to run that.
- **Right button**, or **Command-click**: opens a link, a file, a `[[note]]` or a `#heading`. A note is a file beside this one, and it's made if it isn't there yet. On any other word it finds the next place it appears, and with Shift, the one before.
- **Control-click**: the usual menu, with spelling.

A click in ordinary text runs nothing. A command does run at once, though, so read one you didn't write before you click it.

Click this with the middle button: `2+2*3`

Click this with the right one: [Edit](#edit)

## The tag line

The line at the top of the window is for commands. Click a word there with the middle button to run it. After the bar, write whatever you like to have handy. It's kept with the file.

Press Return to run what you just typed. If a command has spaces in it and you're clicking it later, drag the middle button across all of it.

- `Undo` and `Redo`
- `Put` saves, and `Del` closes the window. `New` opens an empty one.
- `Look` finds the selected text, or what follows it, as in `Look mouse`
- `Cut`, `Snarf` and `Paste`. Snarf is an old word for copy.
- `Words` opens your own commands, `Scripts` describes your scripts, and `Help` opens this

What a command writes appears under the tag line. **Insert** puts it in your text.

## Edit

Edit changes text by pattern. It's *where*, then *what*: `Edit 3,5d` is lines 3 to 5, delete. With no *where*, it works on the selection.

Everything one Edit does undoes together, so try things, then `Undo`.

In the tag line you can leave off the word Edit before a comma, and before s, x, y, g or v followed by a slash. So `,s/cat/dog/g` works too.

### Where

- `Edit 5` goes to line 5
- `Edit 3,5d` deletes lines 3 to 5
- `Edit 3,$d` deletes from line 3 to the end
- `Edit ,d` deletes everything, since a comma by itself is the whole text
- `Edit /cat/d` deletes the next cat, and `Edit ?cat?d` the one before
- `Edit /cat/+1d` deletes the line after the next cat
- `Edit /start/;/stop/d` deletes from start to the stop after it

### What

- `Edit s/cat/dog/` swaps the first cat in the selection for a dog
- `Edit ,s/cat/dog/g` swaps every cat in the text
- `Edit c/new words/` changes the selection to this
- `Edit 1i/Title\n/` inserts before line 1
- `Edit $a/The end\n/` adds after the last line
- `Edit 3m0` moves line 3 to the top
- `Edit 3t3` copies line 3 below itself
- `Edit ,s/(\w+), (\w+)/\2 \1/g` turns Lovelace, Ada into Ada Lovelace

In a replacement, `&` is what was found, `\1` is the first part in brackets, and `\n` is a new line. Another mark can stand in for the slashes, as in `Edit ,s|/usr/|/opt/|g`.

### Over and over

This is the best of it. **x** finds every match and runs a command on each. By itself it takes every line. **g** goes on only if the piece has a match, and **v** only if it hasn't.

- `Edit ,x/colou?r/c/hue/` changes every one
- `Edit ,x g/TODO/d` deletes lines with TODO in them
- `Edit ,x v/\S/d` deletes blank lines

Read it from left to right: each step narrows down what the last one found.

### For Markdown

- `Edit x s/^/> /` quotes the selected lines
- `Edit x s/^/- /` makes them a list, and `Edit x s/^/- [ ] /` a list of tasks
- `Edit ,x s/^- \[ \]/- [x]/` ticks every task
- `Edit ,x/^#+ /i/#/` makes every heading one level smaller
- `Edit ,x/^#+ .*\n/p` lists the headings
- `Edit ,s/\*\*(.+?)\*\*/\1/g` takes out the bold
- `Edit ,x/\[[^\]]*\]\(http[^)]*\)/p` shows every web link

### Looking without changing

- `Edit ,x g/TODO/p` prints the lines with TODO in them
- `Edit ,x/TODO/=` lists which lines they're on
- `Edit ,>wc -w` counts the words

Patterns are the Mac's own regular expressions. `.` is any character but a new line, `\w` a letter or digit, `\d` a digit, `\S` anything but a space, and `^` and `$` the ends of a line. Put a backslash before a mark such as `*` or `[` to mean the mark itself. Start with `(?i)` to ignore capitals.

## The shell

Anything that isn't one of the commands above runs in your login shell, in the document's folder.

- `ls -l` shows what it writes under the tag line
- `|sort` passes the selection through a command and puts back what comes out
- `<date` replaces the selection with what a command writes, or adds it at the cursor
- `>wc` passes the selection to a command and shows what it says

`Edit ,|sort` does the same with the whole text. A command in a code block runs a line at a time, along with any lines a backslash joins to it:

```sh
echo one line
echo two lines \
  joined
```

Command-. stops a command that's taking too long.

## Sums and your own words

Run a sum for its answer: `sqrt(2)*10^3`. It can have + - * / % ^, brackets, pi, e, sqrt, sin, cos, tan, ln, log and abs.

`Words` opens a file of commands you make up, one to a line, as *word = what it does*. Tagline uses the same file. Where a word has `$*` in it, that's what you write after it or, if you write nothing, the selected text. So select something, then run `g` to search for it. To begin with there are `g` for Google, `w` for Wikipedia, `map` for Maps and `hn` for Hacker News.

## Scripts

A script is a file of shell commands with a name of its own, for anything too long for `Words`. Tagline and Manicule share them, so one you write in either runs in both.

- `Scripts` opens a page that describes them all, those that come with it and your own. A right-click on a name there opens the script.
- `Scripts hello` opens the one called hello, and makes it if it's new. Write it, `Put`, and then `hello` runs it from any document. A comment at the top, saying what it does, is what goes on the page.

Some open a list in a window of its own, where a right-click on a line goes to that place, as `outline` does with this guide's headings. Others change the text you've selected, with a `|` in front of the name, or write something at the cursor, with a `<`.

A script can work Manicule's windows too, with one command, `tagline`, named after the app it began in. These work from here as well:

- `tagline list` shows every window's number and name
- `tagline read | wc -w` counts the words in this one
- `tagline read | sort | tagline write` sorts its lines, and `Undo` puts them back

There are also `tagline add`, which puts text on the end, `tagline open notes.md`, which opens a file or a new window and prints its number, and `tagline run`, as in `tagline run Edit ,s/cat/dog/g`. Give a number, as in `tagline read 2`, for a window other than this one. In Manicule they reach Manicule's windows, and in Tagline, Tagline's.

## Keys

- **Command-L** goes to the tag line, and **Escape** comes back
- **Return** in the tag line runs what you typed, or the selection, or the word at the cursor
- **Command-Return** in the text runs the selection, or the code at the cursor
- **Command-.** stops a command
- **View > Tag Line** hides the tag line
