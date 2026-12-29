# Fonts

`overpass-latin-700-normal.woff` and `overpass-latin-800-normal.woff` are Overpass Bold and ExtraBold (Latin subset), used for the
lettering on road signs (`scripts/run_signs.gd`, set in `CFG.signs.font` and `font_heavy`). Overpass is an open-source
interpretation of Highway Gothic, the FHWA alphabet on real American road signs.

- Copyright 2021 The Overpass Project Authors (https://github.com/RedHatOfficial/Overpass)
- Licence: SIL Open Font License 1.1, in `OFL.txt`. It allows bundling the fonts in a commercial game; the licence file must ship with them.
- The files are unchanged copies from the npm package `@fontsource/overpass` 5.3.1.

The menus (`scripts/ui.gd`) use three more families, Latin subset, all under the SIL Open Font License 1.1:

- Barlow Condensed SemiBold, Bold and ExtraBold: everything you read. Copyright 2017 The Barlow Project Authors. Licence in `OFL-BarlowCondensed.txt`. From `@fontsource/barlow-condensed`.
- Saira Stencil One: the yellow buttons. Copyright 2019 The Saira Stencil Project Authors. Licence in `OFL-SairaStencilOne.txt`. From `@fontsource/saira-stencil-one`.
- Kalam Regular and Bold: chalk writing. Copyright 2014 Indian Type Foundry. Licence in `OFL-Kalam.txt`. From `@fontsource/kalam`.

## letters/

`letters/<name>.res` is what the menus and the dash really draw with, one file for each of `UI.FONTS` in `scripts/ui.gd`. Every letter is in there once, and every sign the font has for some that stand together (fi, fl, ffi, --), as a picture that
says how far each point is from the letter's edge, and the graphics chip draws any size and any outline from it. They are made out of the files above:

    godot --headless --path . -s tools/fonts/letters.gd

Run that again when one of the six fonts changes, or when a page needs a letter that is not among them (`--trip-test --only=smooth_letters` says so).
Why, and what is put right on the way, stands at the top of `tools/fonts/letters.gd`.
