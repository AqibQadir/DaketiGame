# Supplied media update

- MainVideo2.mp4 → assets/videos/main_video_2.mp4. Full duration: 23.5417 seconds; loops without trimming. Matching first-frame poster: assets/images/main_video_2_poster.jpg, extracted with AVFoundation.
- Male.png → assets/images/player_male.png.
- Female.png → assets/images/player_female.png.
- nameplate.png → assets/images/player_nameplate.png (transparent cutout).

Uploaded account photos take priority over default avatars. The account's locally saved profile gender selects its default avatar. Other players and AI retain their existing avatar artwork. Male/female artwork is only the account owner's default avatar. The supplied red nameplate displays city names; player name/score badges keep their existing green style.

## Nameplate preparation

Built-in imagegen tool; background extraction only. Original file was preserved.

Prompt:

> Edit target: the supplied ornate red/orange Pakistani floral peacock nameplate. Background-extraction only: remove ALL exterior charcoal gray background and white rectangular margin to genuine transparent alpha. Preserve the entire ornate outline, peacocks, flowers, gold trim, red empty center, proportions and colors exactly. No text, no added objects. Output tightly framed horizontal transparent PNG with small transparent padding. This is a game name banner asset.
