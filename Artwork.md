# Relevé artwork

## The dancer and the routine covers

Both are original drawings made by the Python scripts in `Tools/dancer`, with no image generator. They need numpy, opencv, pillow and pycairo.

- `python3 Tools/dancer/parts.py` draws the parts of the head into `Artwork/Dancer`. Hair, skin, eyes and ribbons are grey, and the app colours them in.
- `python3 Tools/dancer/covers.py` paints the three rooms into the asset catalog. The app places your dancer in them.
- `App/Illustrations.swift` draws the body, clothes and equipment. `App/Poses.swift` holds the position for each exercise.

The covers before 1.9.0 were made with an image generator. They and their prompts are in the Git history.

## Assets.xcassets/AppIcon.appiconset/Releve.png

Painted with GPT Image 2.5 through ElevenLabs, then edited once, and the background matched to the chalky pink of the first version. Prompts:

Square full-bleed app icon artwork, genuinely hand-painted by a human illustrator. Idea: close crop on a dancer's lower legs and feet rising en pointe (relevé) in blush satin pointe shoes, balanced on top of a rolled lilac yoga mat lying horizontally whose spiral end is visible, with one small pink dumbbell resting beside it. Playful, elegant, storybook feeling. Loose gouache and ink, uneven dark plum brush lines, dry-brush texture, visible paper grain. Simple bold composition that reads at tiny size. No text, signature, border, rounded corners, 3D or vector look.

Edit: the whole background becomes the same chalky blush pink. The ribbons are the same pale blush satin as the shoes, neatly wrapped around both ankles with the ends tucked in. The mat is a slightly lighter lilac.
