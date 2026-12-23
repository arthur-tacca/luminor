"""What the scripts that make the pictures have in common: where a picture
goes, and what can be said to them on the command line."""
import os
import sys
import time

import kit

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))


class Bench:
    """Where the pictures of one look are made, or of some that are much alike.

    A picture is first taken as it is, into [raw], which is not kept. Then it
    is finished and put into the folder of the look, by [out]."""

    def __init__(self, look, raw=''):
        self.look = look
        self.draft = False
        self.made = {}
        self._raw = os.path.join(ROOT, 'build', 'art', raw) if raw else os.path.join(ROOT, 'build', 'art')
        self.folder = os.path.join(ROOT, 'assets', 'looks')

    def makes(self, f):
        """Marks a function that makes pictures. Which ones is in its `names`."""
        self.made[f.__name__] = f
        return f

    def raw(self, name):
        os.makedirs(self._raw, exist_ok=True)
        return os.path.join(self._raw, name + '.png')

    def out(self, name):
        os.makedirs(os.path.join(self.folder, self.look), exist_ok=True)
        return os.path.join(self.folder, self.look, name + '.webp')

    def begin(self, samples, size):
        """A new scene. [size] and [samples] are what a finished picture has."""
        if self.draft:
            samples, size = max(12, samples // 5), tuple(s // 2 for s in size)
        return kit.fresh(samples, size)

    def told(self, args):
        """What is left of [args] when it has been seen whether this is only a
        draft."""
        if '--draft' in args:
            args = [a for a in args if a != '--draft']
            self.draft = True
            self._raw, self.folder = os.path.join(self._raw, 'draft'), os.path.join(self._raw, 'draft-out')
        return args

    def make(self, args, names=None):
        """Makes what [args] ask for, out of what there is: [names] says which
        pictures those are, if not all."""
        names = names or {what: f.names for what, f in self.made.items()}
        if not args or args[0] not in names:
            sys.exit(f'What to make: {", ".join(names)}')
        for name in args[1:] or names[args[0]]:
            started = time.time()
            self.made[args[0]](name)
            print(args[0], name, round(time.time() - started, 1), 's', flush=True)
