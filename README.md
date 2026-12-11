# Zomboid Game Patches

Independent Project Zomboid Build 42 fixes. The project is in development.

[Read the docs](https://battleguard.github.io/zomboid-game-patches/) for the fix catalog and contribution process.

## Run the tests

With Python 3.13 and uv, run from the repository root:

```sh
uv run --python 3.13 --with-requirements requirements-test.txt python -m unittest discover -s tests -v
```

Each fix has a Lua file, a Lua regression test and a Markdown page that share the same filename stem. Tests run in Lua 5.1. Verify game API, UI and save behavior in an isolated Build 42 game.

Licensed under [MIT](LICENSE).
