"""Tomorrow Night Eighties colors approximated in the xterm 256-color palette."""

from curses import tigetnum

from ranger.colorschemes.default import Default
from ranger.gui.color import bold, default, normal, reverse


EXTENDED_COLORS = tigetnum("colors") >= 256
CHROME = 236
SELECTION = 239
TEXT = 252
MUTED = 244
RED = 210
ORANGE = 209
YELLOW = 221
GREEN = 150
AQUA = 80
BLUE = 110


class Scheme(Default):
    progress_bar_color = 24 if EXTENDED_COLORS else Default.progress_bar_color

    def use(self, context):
        fg, bg, attr = super().use(context)
        if not EXTENDED_COLORS:
            return fg, bg, attr

        if context.in_titlebar:
            if context.tab and context.good:
                return AQUA, SELECTION, bold
            if context.directory or context.link:
                return BLUE, CHROME, bold
            if context.key or context.keybuffer:
                return AQUA, CHROME, bold
            if context.hostname and context.bad:
                return RED, CHROME, bold
            return TEXT, CHROME, normal

        if context.in_browser:
            if context.border or context.empty:
                return MUTED, default, normal
            if context.error:
                return RED, default, bold
            if context.selected:
                fg = TEXT if fg == default else fg
                bg = SELECTION
                attr &= ~reverse

            if context.badinfo:
                fg = RED
            elif context.cut:
                return ORANGE, bg, attr | bold
            elif context.copied:
                return GREEN, bg, attr | bold
            elif context.marked:
                return YELLOW, bg, attr | bold
            elif context.link:
                fg = AQUA if context.good else RED
            elif context.directory and not (context.tag_marker or context.line_number
                                            or context.vcsfile or context.vcsremote):
                fg = BLUE

        if context.in_statusbar and context.message:
            return (RED if context.bad else AQUA), CHROME, bold
        return fg, bg, attr
