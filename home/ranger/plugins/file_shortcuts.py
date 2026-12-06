"""Show the file shortcuts next to Ranger's path and tabs."""

from ranger.gui.bar import BarSide
from ranger.gui.widgets import titlebar


FILE_SHORTCUTS = (("yy", "Copy"), ("dd", "Cut"), ("pp", "Paste"))
SHORTCUTS = (("Space", "Select"), *FILE_SHORTCUTS, ("?", "Help"))


class ShortcutTitleBar(titlebar.TitleBar):
    def _get_right_part(self, bar):
        super()._get_right_part(bar)
        # Leave part of the path visible and reserve room for Ranger's tabs.
        reserved = bar.right.sumsize() + min(bar.left.sumsize(), 20)
        available = self.wid - max(reserved, bar.fixedsize())

        for shortcuts in (SHORTCUTS, FILE_SHORTCUTS):
            hints = BarSide("in_titlebar")
            for key, label in shortcuts:
                hints.add(f"  {key}", "key", fixed=True)
                hints.add(f" {label}", "text", fixed=True)
            if hints.sumsize() <= available:
                # The leading spaces also leave room for Ranger's activity indicator.
                bar.right[:0] = hints
                break


# Ranger imports the title bar class when it builds the UI, after loading plugins.
titlebar.TitleBar = ShortcutTitleBar
