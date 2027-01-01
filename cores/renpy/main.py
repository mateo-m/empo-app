# SPDX-License-Identifier: GPL-3.0-only
# Copyright (C) 2026 Mateo M. Additional terms apply: see ADDITIONAL-TERMS.md.

# The start script of the core. Runs renpy.py, the start script of
# Ren'Py, which the framework has as renpy_start.py. This file runs on
# Python 2.7 and on Python 3.

import os
import sys
import webbrowser

sys.path.append(os.path.dirname(os.path.abspath(__file__)))

import renpy
import renpy_start

pause_reasons = set()


def path_to_saves(gamedir, save_directory=None):
    """
    The saves of a game go to --savedir. "tokens" is the private key that
    signs the saves of all games. The other caller copies the scripts of
    a game that is not a release, which only its developer needs.
    """

    if save_directory == "tokens":
        return os.environ["EMPO_RENPY_SIGNING_KEY_FOLDER"]
    return None


renpy_start.path_to_saves = path_to_saves


def path_to_gamedir(basedir, name):
    """
    Ren'Py first looks for a folder with the name of the program, which is
    a file of this framework and not of the game.
    """

    return os.path.join(basedir, "game")


renpy_start.path_to_gamedir = path_to_gamedir


def open_link(url, new=0, autoraise=True):
    """
    On iOS, Ren'Py 7 opens a link with openURL:, which iOS refuses.
    """

    from pyobjus import autoclass, objc_str

    return bool(autoclass("EmpoRenpyLink").open_(objc_str(url)))


webbrowser.open = webbrowser.open_new = webbrowser.open_new_tab = open_link


def parse_test(l, loc):
    name = l.require(l.name)
    l.advance()
    return renpy.test.testast.TestCase(loc, block=[], name=name, parent=None)


def ignore_test(node, state=None):
    pass


def init_saves():
    """
    On a computer, Ren'Py also keeps each save in game/saves. After the
    person deletes or restores the saves in Empo, the old ones would come
    back from there. Ren'Py leaves that folder out in a Mac app.
    """

    renpy.macapp = True
    try:
        init_save_locations()
    finally:
        renpy.macapp = False


def screen_size():
    """
    Ren'Py never reports less than 256 points, but a wide game on an
    iPhone held upright is lower than that.
    """

    size = renpy.display.core.pygame.display.get_size()
    return size and (max(size[0], 1), max(size[1], 1))


def save_and_report(interface):
    """
    Ren'Py calls this on iOS when the game pauses.
    """

    from pyobjus import autoclass

    try:
        mobile_save(interface)
    finally:
        autoclass("EmpoRenpyLink").gameSaved()


def pause_sound(reason="game"):
    """
    Ren'Py gives no reason. The bridge gives "iOS" when iOS stops the
    sound, for example for a call.
    """

    pause_reasons.add(reason)
    pause_all()


def resume_sound(reason="game"):
    """
    The end of a call must not start the sound of a paused game.

    The clock of a movie moves only when the game draws a frame. Without
    the time of the pause, Ren'Py takes a movie for late after the pause,
    and stops its picture when that is more than five seconds.
    """

    pause_reasons.discard(reason)
    if not pause_reasons:
        renpy.audio.audio.advance_time()
        unpause_all()


def load_picture(texture, surface, properties):
    """
    iOS ends a game process that uses more than about 300 MB, and the
    pictures of a game can take more. Empo lends the process memory for
    them, but a picture there has no mipmaps. A game can still ask for
    mipmaps.
    """

    from_surface(texture, surface, dict({"mipmap": False}, **properties))


def get_picture(cache, *args, **kwargs):
    """
    An effect such as blur reads the mipmaps of a picture. Without
    cached_texture, Ren'Py draws the picture to a new texture for the
    effect, and that one has mipmaps.
    """

    rv = get_cached_picture(cache, *args, **kwargs)
    if isinstance(rv, renpy.display.render.Render):
        texture = rv.cached_texture
        if isinstance(texture, renpy.gl2.gl2texture.Texture) and not texture.properties["mipmap"]:
            rv.cached_texture = None
    return rv


def set_config(config, name, value):
    """
    Ren'Py turns on developer mode for a game without script_version.txt,
    and that mode stops the game on small mistakes.
    """

    if name == "default_developer":
        value = False
        set_config_value(config, "developer", value)
    set_config_value(config, name, value)


def import_all():
    global from_surface, get_cached_picture, init_save_locations, mobile_save
    global pause_all, set_config_value, unpause_all

    import_modules()

    set_config_value = renpy.defaultstore._Config.__setattr__
    renpy.defaultstore._Config.__setattr__ = set_config

    init_save_locations = renpy.savelocation.init
    renpy.savelocation.init = init_saves
    renpy.display.core.get_size = screen_size

    mobile_save = renpy.display.core.Interface.mobile_save
    renpy.display.core.Interface.mobile_save = save_and_report

    pause_all = renpy.audio.audio.pause_all
    renpy.audio.audio.pause_all = pause_sound
    unpause_all = renpy.audio.audio.unpause_all
    renpy.audio.audio.unpause_all = resume_sound

    if "EMPO_RENPY_GAME_PROCESS" in os.environ:
        from_surface = renpy.gl2.gl2texture.Texture.from_surface
        renpy.gl2.gl2texture.Texture.from_surface = load_picture
        get_cached_picture = renpy.display.im.Cache.get
        renpy.display.im.Cache.get = get_picture

    # An app cannot start a second copy of itself, so the game only ends.
    renpy.game.QuitException.relaunch = property(lambda e: False, lambda e, value: None)
    if renpy.version_tuple[0] >= 8:
        ignore_tests()


def ignore_tests():
    """
    A game can include the tests of its developer. Empo never runs them,
    and Ren'Py 8.6 stops on the ones made with an older Ren'Py. Their
    syntax and their compiled data changed.
    """

    testast = renpy.test.testast
    testast.Node.__setstate__ = ignore_test
    for name in ("Pattern", "Jump", "Call"):
        if not hasattr(testast, name):
            setattr(testast, name, testast.Node)

    renpy.test.testparser.testcase_statement = parse_test
    renpy.test.testparser.testsuite_statement = parse_test
    renpy.test.testexecution.register_testcase = ignore_test


import_modules = renpy.import_all
renpy.import_all = import_all

try:
    renpy_start.main()
except SystemExit as e:
    # Python would call exit(), which ends Empo with the game. An error
    # that is not SystemExit makes launcher_main return 1.
    if e.code:
        raise RuntimeError("Ren'Py ended with status %s" % e.code)
