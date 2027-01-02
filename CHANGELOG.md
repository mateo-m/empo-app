# Changelog

## 0.15.1 - 2027-01-02

### Features

- Announce controller navigation, RPG Maker 2000 and 2003, and Ren'Py in what's new (#438) ([`017d0e1`](https://github.com/mateo-m/empo-app/commit/017d0e17a772f0cdab53a45067ac43a45e9f67a2))

## 0.15.0 - 2027-01-02

### Bug Fixes

- Keep the picture of a movie after a pause (#430) ([`2c4684a`](https://github.com/mateo-m/empo-app/commit/2c4684aadb55e0ec92322107490166e7aba382f7))
- Keep the backup records when another connection locks them (#429) ([`8d543d1`](https://github.com/mateo-m/empo-app/commit/8d543d1a6965ea6a5c465fd91e97a33e69d54a48))
- Hold a movie during a call and keep the sound when headphones go away (#432) ([`c1da237`](https://github.com/mateo-m/empo-app/commit/c1da2374ddce11ea59cf50225a5a878a4743c87d))
- Keep taps on the card that shows, not the cropped part of its cover (#433) ([`28866b7`](https://github.com/mateo-m/empo-app/commit/28866b791b4a200353c6de57ab2e2ebf3f1afe25))
- Draw at the window's new size so full screen on the Mac shows no old picture (mateo-m/mkxp-z-apple-mobile#166) ([`a279cf0`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/a279cf064934664a5e0226e10adf3d9bf20943e4))

### Features

- Import and play Ren'Py games (#425) ([`5480d0e`](https://github.com/mateo-m/empo-app/commit/5480d0eede0138bbe45356555b22b27742df5568))
- Add an EasyRPG core that plays RPG Maker 2000 and 2003 games (#422) ([`f35292c`](https://github.com/mateo-m/empo-app/commit/f35292caafdd6b00114fc4d4246e84cc958af8d1))
- Move through the library, sheets, and settings with a controller (#411) ([`7afb5ad`](https://github.com/mateo-m/empo-app/commit/7afb5adf37f8c529e4b96202bc8490f3f90f12c9))
- Reach pickers, menus, sliders and links with a controller (#415) ([`ab1bef1`](https://github.com/mateo-m/empo-app/commit/ab1bef1af0156c636b146062cf571e7cb35271f5))
- Answer dialogs with a controller (#417) ([`8aef21b`](https://github.com/mateo-m/empo-app/commit/8aef21b4ecf9cce69387ab850e38a09ab24fdc99))
- Open the More menu with Select and show when Y has more actions (#418) ([`5021560`](https://github.com/mateo-m/empo-app/commit/5021560e4cadaa1bbadbbbc48d3a545d6b0ad79c))
- Type with a controller on a keyboard of Empo's own (#421) ([`7cb4fcf`](https://github.com/mateo-m/empo-app/commit/7cb4fcfcf282c167fe607cc291d06718716efb96))
- Sign in to Google Drive on a phone when a controller is in use (#424) ([`02efdb7`](https://github.com/mateo-m/empo-app/commit/02efdb7d98414d9385e41518405d6c72bf725f7d))
- Move through the library, settings and game windows with a controller (#426) ([`92aec92`](https://github.com/mateo-m/empo-app/commit/92aec921bb6d418ad3d442d4948b715b58e415f9))
- Replace the system alerts with Empo dialogs (#427) ([`cb982d1`](https://github.com/mateo-m/empo-app/commit/cb982d1296d3482a806d392b74c42f09713bfa6a))
- Add a controller menu and Empo dialogs to the game window (#428) ([`5f33ac0`](https://github.com/mateo-m/empo-app/commit/5f33ac012e6aa79598a6e11b4a0759e2413986e0))
- Give the focus ring the shape and color of the focused item (#435) ([`0250ed5`](https://github.com/mateo-m/empo-app/commit/0250ed5b30612427c11cdb387c5bfc66b9e66abf))

### Other

- Update mimalloc to v3.7.3 (#437) ([`7fcf23b`](https://github.com/mateo-m/empo-app/commit/7fcf23b2d999c74c92617add37a2199a467fe28b))
- Update the core and ANGLE pins (#436) ([`4869479`](https://github.com/mateo-m/empo-app/commit/486947919fdf400d9cc7ed0d860a0261214f2b61))

## 0.14.5 - 2027-01-01

### Bug Fixes

- Start Pokemon Anil after its VSync option is turned off (#420) ([`1e3962e`](https://github.com/mateo-m/empo-app/commit/1e3962e1156d5a6b3b4033151fe8178bc81935a0))
- Accept games whose mkxp.json has comments (#423) ([`b58042e`](https://github.com/mateo-m/empo-app/commit/b58042e37f3d10c2c91132470de1bf1877086285))
- Read an mkxp.json with extra commas so Pokemon Anil starts after VSync is turned off (mateo-m/mkxp-z-apple-mobile#165) ([`cea63cb`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/cea63cb3b1f617cd9a0b43133a0717646f920cf6))

## 0.14.4 - 2026-12-31

### Features

- Report freezes, and whether the player had left before a crash (#414) ([`177b4c0`](https://github.com/mateo-m/empo-app/commit/177b4c04033ca3b9e3a9eaa22c0ea30341a5442f))

## 0.14.3 - 2026-12-31

### Bug Fixes

- Send the pixels of set_pixel to the GPU in one upload so trainer battles do not freeze (mateo-m/mkxp-z-apple-mobile#162) ([`02338af`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/02338af9ffb1465c559387a12fef6d08d6e0420f))
- Write ANGLE's error messages to the debug log so a report shows why graphics did not start (mateo-m/mkxp-z-apple-mobile#163) ([`f36cee3`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/f36cee30c0d28a8332b41d1ccf6f4ff4ba653355))
- Turn off error reports without waiting for the server (#408) ([`39758ef`](https://github.com/mateo-m/empo-app/commit/39758ef238d41b03a4652e83defd3ab4e4bc89e2))

### Other

- Update the core and ANGLE pins (#403) ([`10667ed`](https://github.com/mateo-m/empo-app/commit/10667ed3cbba8360b80b2945c4ac20e5c12b13d3))
- Update the core and ANGLE pins (#405) ([`a9b5dc5`](https://github.com/mateo-m/empo-app/commit/a9b5dc587e6306c650869e29dcb9e23e828d52e8))

## 0.14.2 - 2026-12-26

### Bug Fixes

- Keep a game's fonts in a whole-game backup (#398) ([`0d83909`](https://github.com/mateo-m/empo-app/commit/0d8390973498c58ec06fb2ab77efc87b5f64fb52))
- Start the backup when resume comes after the automatic one ended (#399) ([`38ccc40`](https://github.com/mateo-m/empo-app/commit/38ccc405e4b038eeb31506caa69b35f278e0b247))
- Report no size limit so Essentials games draw tiles low in tall tilesets (mateo-m/mkxp-z-apple-mobile#154) ([`a611af9`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/a611af939e22b46bff604d270f25e26cf8bc46bc))
- Give bitmaps a memory address so games keep the screenshot in a save (mateo-m/mkxp-z-apple-mobile#160) ([`8e6c678`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/8e6c6788ef7299149ac4385d403444f9e9bb8771))
- Load still GIFs larger than the GPU texture limit (mateo-m/mkxp-z-apple-mobile#156) ([`8bdb229`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/8bdb2299f4b7e6d91dd30e61ca1d3f9ad603e986))
- Fill the whole screen when a viewport covers it at high resolution (mateo-m/mkxp-z-apple-mobile#155) ([`5c10112`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/5c1011295da88f7df2371301100f1aad075b5b00))
- Let a check for a missing constant raise NameError so scripts skip add-ons a game lacks (mateo-m/mkxp-z-apple-mobile#158) ([`7803535`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/7803535e82971cfa8efa24564f0ab3193f024072))
- Read and write the pixels the player sees in high-res mode (mateo-m/mkxp-z-apple-mobile#157) ([`2e5aef4`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/2e5aef4a7e6b5f6cf139b52071322e5ee64edae3))
- Draw every map tile when a frame has many draws (mateo-m/psdk-apple-mobile#11) ([`9a9c44e`](https://github.com/mateo-m/psdk-apple-mobile/commit/9a9c44e18830f01c88e7d8cd1dc436827fabb4dc))

### Other

- Keep the commit id out of the Swift module (#382) ([`b74c47f`](https://github.com/mateo-m/empo-app/commit/b74c47fd6d778ff246b20f65d95d9689510dc9f3))
- Update the core and ANGLE pins (#400) ([`1e62f8e`](https://github.com/mateo-m/empo-app/commit/1e62f8ed11af17009566a30067ac9d985b627b18))

### Performance

- Download only the Sentry binary that Empo links (#379) ([`2355f26`](https://github.com/mateo-m/empo-app/commit/2355f2695d444f3e494a1113702622b13ab8ca3d))
- Share the downloaded cores and ANGLE between worktrees (#380) ([`64f437c`](https://github.com/mateo-m/empo-app/commit/64f437c3fa56250375c1da1868ace2b05263c9da))
- Stop the game folder search at the first match (#389) ([`652be62`](https://github.com/mateo-m/empo-app/commit/652be620321b8804bcc5fac3c4ea5443a877c3fb))
- Stop blank rows after a switch between grid and list (#391) ([`1c60a46`](https://github.com/mateo-m/empo-app/commit/1c60a463f2a9e64dca27907ef8f25faf55c052b4))
- Keep only the blob hashes while the cleanup reads the snapshots (#397) ([`ab9128f`](https://github.com/mateo-m/empo-app/commit/ab9128fb3a01b7019a6cf5d3606bb2d6ec305caf))
- Search a game for its sound font without a query for each file (#388) ([`0ffea50`](https://github.com/mateo-m/empo-app/commit/0ffea50c0732dea0ce452f05552e31b4330b83ce))
- Keep the script scan of each game after an app update (#387) ([`c8dc1fd`](https://github.com/mateo-m/empo-app/commit/c8dc1fd09dbcb70a6b0378f0e0d4c004ca8bacbb))
- Save one row per uploaded file instead of the whole list (#390) ([`b29bbaa`](https://github.com/mateo-m/empo-app/commit/b29bbaaa578198ca19a9baf39a0865c1eb6013d0))
- Look up watched files instead of comparing every file with each one (#393) ([`56adda4`](https://github.com/mateo-m/empo-app/commit/56adda42f3a9e2a6284a712f20aa37430aacaf13))
- Find the devices on a WebDAV server without reading every folder (#394) ([`83b60e3`](https://github.com/mateo-m/empo-app/commit/83b60e3c18ecde26f0c7198f5239830868399d0b))
- Delete the leftovers of a killed import in the background (#392) ([`e1b17c2`](https://github.com/mateo-m/empo-app/commit/e1b17c2ff409dc593e1d9391a6c614ff5a5be205))
- Save the size of each game instead of reading every file list (#395) ([`f67649d`](https://github.com/mateo-m/empo-app/commit/f67649d86eff3f4cc86a29993537e2edca707b41))
- Read file types from the folder listing when a game starts (mateo-m/mkxp-z-apple-mobile#152) ([`c0f858d`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/c0f858dec731d836aa75b127ea0043bf19ed48b2))
- List a folder again for a missing file only when the folder changed (mateo-m/mkxp-z-apple-mobile#153) ([`5a4f43b`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/5a4f43bf6805425c801fb1d8d2711dd4511a6ae7))
- Show mv pictures while an ogg track converts (mateo-m/mvmz-apple-mobile#19) ([`0009511`](https://github.com/mateo-m/mvmz-apple-mobile/commit/000951182447cc832ec51f33a1d9343caed25ebb))

## 0.14.1 - 2026-12-21

### Bug Fixes

- Refuse a sign-in to another account for a saved location (#371) ([`52cf94d`](https://github.com/mateo-m/empo-app/commit/52cf94da3bb01213960a2e83cd0a08d13d6e3dea))
- Print a lone % at the end of a format string in legacy scripts (mateo-m/mkxp-z-apple-mobile#145) ([`3388b22`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/3388b22a596afbf7ba21bb6fb4d56f1bb32c6549))
- Stop the endless loop when a game prepends its own snap_to_bitmap (mateo-m/mkxp-z-apple-mobile#144) ([`3889236`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/3889236ca2f884298f6dc22f66d123984e174996))
- Read and write the ini files that games keep settings in (mateo-m/mkxp-z-apple-mobile#148) ([`3d25578`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/3d25578375822a8e4cf5982f7ab1cb6b0d61d96b))
- Keep a battle animation going when its frames are skipped (mateo-m/mkxp-z-apple-mobile#149) ([`d930b08`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/d930b08f71500cb55de723f24db16e60066d69f3))
- Let binary and UTF-8 text mix when a game targets Ruby 1.8 (mateo-m/mkxp-z-apple-mobile#147) ([`ccd3f72`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/ccd3f723155d77bfa08290a5efd5eaf2915c2524))
- Let top-level scripts of rgss1 games set instance variables on ruby 3.1 (mateo-m/mkxp-z-apple-mobile#146) ([`68d08a4`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/68d08a45049e252594908803de59fea8e22589d8))
- Give games the windows profile folders and utf-8 env values (mateo-m/mkxp-z-apple-mobile#151) ([`33a4a85`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/33a4a85784874756fa92cc657ced73e35cb6da87))
- List glob results in the windows order so scripts load in the order games expect (mateo-m/mkxp-z-apple-mobile#150) ([`95b81c4`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/95b81c46d28e158930c0e0d9e4fbc6013e95ef9d))
- Start games that load the greenworks Steam library (mateo-m/mvmz-apple-mobile#17) ([`19368f2`](https://github.com/mateo-m/mvmz-apple-mobile/commit/19368f2abf003c658a6c50f87f6b61044085a6ed))
- Play ogg-only mv sounds and keep game videos inside the page on ios (mateo-m/mvmz-apple-mobile#18) ([`dc1ab2d`](https://github.com/mateo-m/mvmz-apple-mobile/commit/dc1ab2d31c0e044f31bff8951e4ffd815b1af16c))

### Other

- Update the core pins (#375) ([`219ef86`](https://github.com/mateo-m/empo-app/commit/219ef8631d1ae42d7a33ba795f8424a7461953f5))

## 0.14.0 - 2026-12-15

### Bug Fixes

- Compute the version marker off the main thread (#367) ([`7244f96`](https://github.com/mateo-m/empo-app/commit/7244f963e7c820f93161d96a3d58685a5ab4d045))
- Send missing windows functions to sentry as logs, not issues (#369) ([`ed3ffa4`](https://github.com/mateo-m/empo-app/commit/ed3ffa47943a0b85c6e52923979aca7d7479048d))
- Stop the freeze when the phone turns while a game loads (#370) ([`43e6f16`](https://github.com/mateo-m/empo-app/commit/43e6f169061b41f79e87da1b4c238337c62aee9a))
- Open get items in games with Arcky's Poke Market (mateo-m/mkxp-z-apple-mobile#141) ([`cf355d8`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/cf355d89e337153a92eed6ddf6f8abd220425b8e))
- Give the hn_light dark sprite stub a bitmap that the game's dispose can free (mateo-m/mkxp-z-apple-mobile#140) ([`b8d6efd`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/b8d6efd6bd569236cb6d221a804a62ee831ac435))
- Stop the audio thread before the movie frees its audio queue (mateo-m/mkxp-z-apple-mobile#143) ([`a14134b`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/a14134bdd91103b2f92fa65aa7325a112077c8fe))
- Let const_get of a missing constant raise NameError (mateo-m/mkxp-z-apple-mobile#142) ([`a7ce043`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/a7ce043a86a6193c0a161770cef607d7aebdd129))
- Give plugins the kernel release of the os module (mateo-m/mvmz-apple-mobile#15) ([`cdba471`](https://github.com/mateo-m/mvmz-apple-mobile/commit/cdba471380057383d617565e1ebf171e57d8a46e))
- Give plugins a child_process module whose calls fail as in Node (mateo-m/mvmz-apple-mobile#16) ([`a4b09f2`](https://github.com/mateo-m/mvmz-apple-mobile/commit/a4b09f24e2e8182aa8cca1806f2065bfe03f81e4))

### Features

- Split oversized bitmaps into GPU page textures and drop the Ruby tilemap patch (mateo-m/mkxp-z-apple-mobile#139) ([`1edfcfe`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/1edfcfec17c2151babeb977a73a145960034152b))

### Other

- Update the core and ANGLE pins (#372) ([`9334d65`](https://github.com/mateo-m/empo-app/commit/9334d65dd80a3e54a10a3e595aae73471dce647d))

## 0.13.2 - 2026-12-07

### Bug Fixes

- Start the game sound again after a call (#364) ([`f0328a6`](https://github.com/mateo-m/empo-app/commit/f0328a67d8c81568c83c6264659ec8d2dd90c56d))
- Give a game loader that does not sort its files the Windows order (mateo-m/mkxp-z-apple-mobile#136) ([`39b07a0`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/39b07a00380040554f5913aac504bf4879e70491))
- Let the host restart the sound device after a call (mateo-m/mkxp-z-apple-mobile#137) ([`297e8ec`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/297e8ec2dbb761760df1ab37e2b9c0c8d59ee768))
- Send a tile past the first page to the paged lookup when a game plugin replaces it (mateo-m/mkxp-z-apple-mobile#138) ([`de58a59`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/de58a5974a34ab2c71c5b996d36e35e165136a64))
- Reopen the sound device when its resume fails (mateo-m/psdk-apple-mobile#10) ([`bcb81ff`](https://github.com/mateo-m/psdk-apple-mobile/commit/bcb81ffee20b37ecb1e766d2e729e7e59afc3ccd))

### Other

- Update the core and ANGLE pins (#363) ([`0d4e0a2`](https://github.com/mateo-m/empo-app/commit/0d4e0a2444d43e1544e827b5e8a73ae9dc4c0ca1))
- Update the core and ANGLE pins (#365) ([`9c11192`](https://github.com/mateo-m/empo-app/commit/9c111927e176f7adc1dc20b4ddf301747193f0cc))

## 0.13.1 - 2026-12-07

### Bug Fixes

- Send one release name for all sideloaded copies (#346) ([`61e1d79`](https://github.com/mateo-m/empo-app/commit/61e1d7912d66437301206c1e6fa0ab8ab59d408c))
- Keep a game that is in a subfolder of another game in that game (#347) ([`d3d4f6b`](https://github.com/mateo-m/empo-app/commit/d3d4f6b4e26bae5ae7e567370f9b6e6e6606c1df))
- Show an alert when a game core cannot open (#357) ([`e1a142a`](https://github.com/mateo-m/empo-app/commit/e1a142aaf5026b7e5bf0c487b264dc7c680e847e))
- Pick Ruby 3.1 for one Ruby 2 syntax line (#356) ([`ba45314`](https://github.com/mateo-m/empo-app/commit/ba45314b74cb296949d69982defb4c4b6361fa29))
- Keep the empty folders of a game (#358) ([`196c7cf`](https://github.com/mateo-m/empo-app/commit/196c7cf7d28746714f9717e25d376ba994c05f5f))
- Drop crashes of other apps that have frames with no binary (#360) ([`73893cb`](https://github.com/mateo-m/empo-app/commit/73893cbf703c57083da5b1c518bbf33ee7418937))
- Search for a game's sound font off the main thread before it starts (#361) ([`51a4a19`](https://github.com/mateo-m/empo-app/commit/51a4a193e56f8a13888d8c842abf10dc05eb4b59))
- Answer AmUtils GetSecurityCode from the game's own files and add SHGetFolderPath (mateo-m/mkxp-z-apple-mobile#130) ([`3b3acd4`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/3b3acd47b729602a76948f0ba9e8ea40909b1254))
- Clear the display data after a screen disconnects (mateo-m/mkxp-z-apple-mobile#132) ([`9ff9fdc`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/9ff9fdc3fc488d447f480db32be9a016d14c55bb))
- Keep the methods that nil already has (mateo-m/mkxp-z-apple-mobile#133) ([`5e1862b`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/5e1862bf6275a0404dea9761ea6351876537ac13))
- Size the ruby 1.8 stack check from the rgss thread (mateo-m/mkxp-z-apple-mobile#134) ([`80a6467`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/80a6467322e365260406775817cacfbf27ea53b8))
- Run the game's own loader to pick the Data/Scripts files (mateo-m/mkxp-z-apple-mobile#135) ([`e4b958a`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/e4b958ae7dd37a6568e0ed95ae777d6ececa7ccf))
- Give plugins the util and process modules (mateo-m/mvmz-apple-mobile#14) ([`06dcced`](https://github.com/mateo-m/mvmz-apple-mobile/commit/06dcced80d672251217fb3412309fc1e5ada3c74))

### Features

- Report each missing Windows function (#355) ([`f96923f`](https://github.com/mateo-m/empo-app/commit/f96923fd932b2590e98dd68515abbac726b53f48))
- Report each missing Windows function to the host (mateo-m/mkxp-z-apple-mobile#131) ([`6268a39`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/6268a39a3ea4038a942bc217c49e5218441efea8))

### Other

- Update the MV/MZ core pin to v13 (#348) ([`651d0d7`](https://github.com/mateo-m/empo-app/commit/651d0d707d3e8c66785dbb0b9a248649345bef89))
- Update mimalloc to v3.7.2 (#352) ([`77370dc`](https://github.com/mateo-m/empo-app/commit/77370dc9254e370e96352731f22db445b3b9c865))
- Update the core pin to v34 (#353) ([`dd349cd`](https://github.com/mateo-m/empo-app/commit/dd349cdc31566a78ccd1b10c1af38d90c10b28b9))
- Update the core and ANGLE pins (#354) ([`0cbe7c4`](https://github.com/mateo-m/empo-app/commit/0cbe7c44606de9b6bdaebd4640034db78833cfa9))
- Update the core pin to v36 (#362) ([`9a5f8f9`](https://github.com/mateo-m/empo-app/commit/9a5f8f957850a4f2b30bc8477555e6ea198a5369))

## 0.13.0 - 2026-11-28

### Features

- Import the rpg maker rtp from the official downloads or a windows folder (#344) ([`9c956c4`](https://github.com/mateo-m/empo-app/commit/9c956c461a65b4b33f865bf18429689f8ffd60f6))
- Announce the rpg maker files in what's new (#345) ([`051d987`](https://github.com/mateo-m/empo-app/commit/051d987e8c397e451b6b65651f6f889bfc65d3e5))

## 0.12.5 - 2026-11-28

### Bug Fixes

- Send no crash report after a start error that the player saw (#329) ([`4f96ddf`](https://github.com/mateo-m/empo-app/commit/4f96ddf3ecbd94ffecd96ace9fd66c13e720299b))
- Write core log lines only to the session log (#330) ([`7202359`](https://github.com/mateo-m/empo-app/commit/7202359f77f7cbd52df384a005bfe5a7146bb26c))
- Center the loading screen on the closed iPhone Duo (#333) ([`a3fc1ab`](https://github.com/mateo-m/empo-app/commit/a3fc1ab710cac31a5638e292147686409ca03680))
- Copy the files next to the www folder of a desktop MV release (#339) ([`39ad56a`](https://github.com/mateo-m/empo-app/commit/39ad56a4cec7cecc085c23bb52c590a69d2207e0))
- Send background ends to sentry as logs, not issues (#340) ([`fa30a4f`](https://github.com/mateo-m/empo-app/commit/fa30a4fca422bd7e0d5e292658242cdad419dc26))
- Restart the game after iOS stops it during play (#341) ([`11706f6`](https://github.com/mateo-m/empo-app/commit/11706f66960b5d2c9afc53c20518776a0d7c8a42))
- Drop the native Win32API branch that loops under a game's own wrap (mateo-m/mkxp-z-apple-mobile#121) ([`aeab88e`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/aeab88efc950dd8a3c73339096a0553f8ce4293b))
- Log a missing Win32API call once without a write to a frozen object (mateo-m/mkxp-z-apple-mobile#122) ([`36aabf9`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/36aabf9f88fd3214720dec5722affef86f484fcf))
- Hide Ruby's socket classes from RGSS games on the 1.8 and 1.9 VMs (mateo-m/mkxp-z-apple-mobile#123) ([`a068c67`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/a068c674393339b8da25cf778f32c376e3c707ff))
- Build the get items adapter on the item mart adapter when the game has one (mateo-m/mkxp-z-apple-mobile#125) ([`50254d3`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/50254d31050dfd1587614cd158bb35fa5d9bd728))
- Pass the arguments of a game's update call to the game's update (mateo-m/mkxp-z-apple-mobile#126) ([`8e91a5d`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/8e91a5d53f0fa760127d43c5a4c1e97fffdd9630))
- Find a file whose accented name is in another unicode form with the path cache off (mateo-m/mkxp-z-apple-mobile#128) ([`e3a462a`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/e3a462a038d9d9cd3c574a4803aaece6d3506007))
- Define save_to_file in the preload so it works with the fix-up scripts off (mateo-m/mkxp-z-apple-mobile#127) ([`4ec91d7`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/4ec91d7338f4cf99ff70995895b456645a1a0211))
- Lock the decoder lock itself, not a copy of it (mateo-m/mkxp-z-apple-mobile#129) ([`b433506`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/b4335068ab797438c0f9f356eb3245b385da5f18))
- Report a main.js error when a plugin sets window.onload after it (mateo-m/mvmz-apple-mobile#7) ([`239f61b`](https://github.com/mateo-m/mvmz-apple-mobile/commit/239f61ba94aef0117e3cfa807bdfb4dcd8328199))
- Give desktop plugins the node calls and platform they need at boot (mateo-m/mvmz-apple-mobile#8) ([`d328233`](https://github.com/mateo-m/mvmz-apple-mobile/commit/d328233add1f672e854cf0c9ee24183140806aa1))
- Give desktop plugins a sha256 crypto module and the script files of the game folder (mateo-m/mvmz-apple-mobile#9) ([`bcbba84`](https://github.com/mateo-m/mvmz-apple-mobile/commit/bcbba8442d51e37f14f9b2934dead30924bae68c))
- Give folder entries file types when a plugin asks (mateo-m/mvmz-apple-mobile#10) ([`342eb1b`](https://github.com/mateo-m/mvmz-apple-mobile/commit/342eb1beb55188fff32806acd2514db55de6c907))
- Give plugins promise file functions (mateo-m/mvmz-apple-mobile#11) ([`810c8b6`](https://github.com/mateo-m/mvmz-apple-mobile/commit/810c8b6c94e80f76f1dc229504839b68299153a0))
- Give plugins a write stream that writes the file when it ends (mateo-m/mvmz-apple-mobile#12) ([`07b07b9`](https://github.com/mateo-m/mvmz-apple-mobile/commit/07b07b9cdd6f774683d45d464133305dbda58418))
- Load the game again after the web content process stops during play (mateo-m/mvmz-apple-mobile#13) ([`9cc5e15`](https://github.com/mateo-m/mvmz-apple-mobile/commit/9cc5e15d02aac132cccc162d1bfb76d537162599))

### Features

- Add the end, memory, and ruby details to the game crash report (#343) ([`8af11c3`](https://github.com/mateo-m/empo-app/commit/8af11c37765857b32b8b3223efca872fc27f9047))
- Bind the hm7_* library (mateo-m/mkxp-z-apple-mobile#124) ([`eff04db`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/eff04db469f0a7b20479299410d67770c91bfe54))

### Other

- Update the core and ANGLE pins (#331) ([`54be5c7`](https://github.com/mateo-m/empo-app/commit/54be5c79ad3dad7d36cca84e13aa5f725e88313a))
- Update the MV/MZ core pin to v7 (#332) ([`6c9cdad`](https://github.com/mateo-m/empo-app/commit/6c9cdadb4d06e7089e9d36bbcaf28ba1a87ecd68))
- Update the MV/MZ core pin to v8 (#334) ([`c4d646b`](https://github.com/mateo-m/empo-app/commit/c4d646bd2b8e3ec42178273edfa97f216e97c8d2))
- Update the MV/MZ core pin to v9 (#335) ([`4cc62f6`](https://github.com/mateo-m/empo-app/commit/4cc62f6c7d51245e96ad520b74f81f66549a3eb0))
- Update the MV/MZ core pin to v10 (#336) ([`1085b64`](https://github.com/mateo-m/empo-app/commit/1085b64fde066adf1fc4c4e84d795e0295560804))
- Update the core pin to v32 (#338) ([`67ecfab`](https://github.com/mateo-m/empo-app/commit/67ecfabd9e65deedb3ced1f874e6d2e9e49dcfd8))
- Update the core pin to v33 (#342) ([`4b1f68b`](https://github.com/mateo-m/empo-app/commit/4b1f68bcbf5621464a8613db781b40fd3381efd2))

## 0.12.4 - 2026-11-26

### Bug Fixes

- Count a press once when a game reads repeat? before trigger? (mateo-m/mkxp-z-apple-mobile#120) ([`67c5455`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/67c5455fc5f024f77d9a77c07b1724ee050b88fa))

### Other

- Update the core and ANGLE pins (#327) ([`ec73ba0`](https://github.com/mateo-m/empo-app/commit/ec73ba0637ccb0ede19f605a69cfca5f4fa0a817))

## 0.12.3 - 2026-11-26

### Bug Fixes

- Read keyword parameters over several lines and skip a huge archived Scripts file (#324) ([`efe58a5`](https://github.com/mateo-m/empo-app/commit/efe58a5f9243ab5baa317d431911366185f0da7e))
- Repeat a held key by the real time it is held (mateo-m/mkxp-z-apple-mobile#118) ([`257d85c`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/257d85c6d8e04335923a90da22da2942a4095b30))
- End the frame work interval before a pause or a dialog wait (mateo-m/mkxp-z-apple-mobile#119) ([`7bbfd6c`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/7bbfd6c8830b7c43e0296ad6f09f74f9bf690e3b))

### Other

- Update the engine pin to v29 (#326) ([`47a1286`](https://github.com/mateo-m/empo-app/commit/47a12866560e53372911e86caad0dc5b2f761c55))

## 0.12.2 - 2026-11-25

### Bug Fixes

- Keep the key repeat delay in real time under fast-forward (mateo-m/mkxp-z-apple-mobile#117) ([`e1fe243`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/e1fe243d91d5f5a88a109b98f24cb846793c8f35))
- Start a GC after each 256 MB of new bitmap pixels (mateo-m/mkxp-z-apple-mobile#116) ([`4bf6313`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/4bf6313ff09aca69649f57079a24768c7a0869f6))

### Other

- Update the engine pin to v28 (#323) ([`aace888`](https://github.com/mateo-m/empo-app/commit/aace88827705320237f50cab017c7ddd827e2401))

## 0.12.1 - 2026-11-25

### Bug Fixes

- Read a keyword parameter as modern ruby grammar (#310) ([`ee3d678`](https://github.com/mateo-m/empo-app/commit/ee3d678ec74971523090e49fe07966ad1b77bb52))
- Read a prepend call as a ruby 1.9 call (#308) ([`677d9e9`](https://github.com/mateo-m/empo-app/commit/677d9e98186d4ecf57668aacacfb3ecd802717b6))
- Read the scripts inside encrypted rgss archives (#309) ([`692cea0`](https://github.com/mateo-m/empo-app/commit/692cea0309b2fd1fbf0be07ccbadc02a3e33dba3))
- Keep the Japanese and Chinese file names of a zip made on Windows (#311) ([`ba141df`](https://github.com/mateo-m/empo-app/commit/ba141df3d20f099d02c4b697409d8e02b355237b))
- Show a 40 fps game evenly on a 120 Hz iPhone (#316) ([`3b862cb`](https://github.com/mateo-m/empo-app/commit/3b862cbeb9720e2f8664ba42ced22faab575598a))
- Show the script error that stops a game at boot (#317) ([`3af4123`](https://github.com/mateo-m/empo-app/commit/3af4123243e6e7efea61e51db3268a3af4c89d3d))
- Convert text in the Win32API stand-ins on Ruby 1.8 (mateo-m/mkxp-z-apple-mobile#100) ([`d84c788`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/d84c7881bf372a57dd56eb068503c175c0f5ae30))
- Open http and https links with System.launch (mateo-m/mkxp-z-apple-mobile#101) ([`d2d1101`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/d2d110108dab92952a3cf51c09baa96993c65313))
- Add the Essentials screen border to the full-screen size (mateo-m/mkxp-z-apple-mobile#102) ([`34b5e80`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/34b5e80104c52380a9d2e973156f3188b36fa0e5))
- Run a frozen screen at the full frame rate (mateo-m/mkxp-z-apple-mobile#103) ([`5e94739`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/5e947390e2ce93943062d691e1265e1ca01cc545))
- Run LonaRPG on Ruby 1.9 (mateo-m/mkxp-z-apple-mobile#109) ([`04f1e46`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/04f1e46d4e1e2ffce511d96cf1f00a4c9dac8429))
- Let LonaRPG start a new game (mateo-m/mkxp-z-apple-mobile#110) ([`026eb09`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/026eb097856dfe831b60dc5e5e350b3cb8cb009c))
- Log the frame rate only when it changes (mateo-m/mkxp-z-apple-mobile#115) ([`45b454b`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/45b454b5225b2a0da35fd4cf4051df93dc7d9be0))
- Split only the .rb files of the Data/Scripts loader (mateo-m/mkxp-z-apple-mobile#114) ([`cb79718`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/cb7971857e085b6e111ed809078269f1e62b6654))
- Read a clear pixel without NaN in high-res mode (mateo-m/mkxp-z-apple-mobile#113) ([`9142d77`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/9142d7720d61f06ac6fd3f2c5363487cd99b8860))
- Skip a patch folder that is missing (mateo-m/mkxp-z-apple-mobile#112) ([`475c36d`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/475c36d800dda57e02d5eacf3ba2931c299255a9))
- End the game only when the first load fails (mateo-m/mvmz-apple-mobile#4) ([`a585f3d`](https://github.com/mateo-m/mvmz-apple-mobile/commit/a585f3d7a2c7f2acb40735f4c3b221e0b5c2db97))
- Report a script error that stops the game before its first frame (mateo-m/mvmz-apple-mobile#5) ([`b9bad68`](https://github.com/mateo-m/mvmz-apple-mobile/commit/b9bad68b7108542d4672f3e03820c4e46f25d3a1))
- Start the game again from its resume point when iOS stops the web content process (mateo-m/mvmz-apple-mobile#6) ([`8475e76`](https://github.com/mateo-m/mvmz-apple-mobile/commit/8475e76c8631d085950eaf1fcac4d17d7f1439f7))
- Load the gems that a game ships, and build bigdecimal (mateo-m/psdk-apple-mobile#9) ([`4407237`](https://github.com/mateo-m/psdk-apple-mobile/commit/440723748589d2fa03c560355addf52c134e2598))

### Features

- Fill the closed iPhone Duo screen and put the toolbar in the top left corner (#315) ([`5383116`](https://github.com/mateo-m/empo-app/commit/5383116b78f90c9362e647622bdc1de78f1d46e5))
- Report games that end while Empo is in the background (#320) ([`06ade18`](https://github.com/mateo-m/empo-app/commit/06ade18d0ad755566875a6725727b5a356be9730))
- Write the frame times to the debug log (mateo-m/mkxp-z-apple-mobile#104) ([`9eb0b60`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/9eb0b601d7b0238f1f63035359811d99c8d29b56))

### Other

- Pass the purchase tests on the first run on a new simulator (#305) ([`350fbe8`](https://github.com/mateo-m/empo-app/commit/350fbe82deafa9c2b55418eecb2b214768f95094))
- Update the engine and PSDK pins (#313) ([`2ca3726`](https://github.com/mateo-m/empo-app/commit/2ca37267b0e7ff174de76221cce49fc650db1b37))
- Update the core and ANGLE pins (#318) ([`bfa6215`](https://github.com/mateo-m/empo-app/commit/bfa6215cf23e91d3441b2ad6d7ac56de967a7c84))
- Update the core and ANGLE pins (#319) ([`cb01b24`](https://github.com/mateo-m/empo-app/commit/cb01b248d2529833f797dce8a5f191e40a727475))
- Update the core and ANGLE pins (#321) ([`5691a50`](https://github.com/mateo-m/empo-app/commit/5691a501c3ffcd5d5e0b01b88fb532ee85a40c53))

### Performance

- Read game files through a buffer (mateo-m/mkxp-z-apple-mobile#105) ([`41244a3`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/41244a3d33aeef9308665841eeea05a16bac0817))
- Give the game thread a frame deadline so that iOS runs it on the fast cores (mateo-m/mkxp-z-apple-mobile#108) ([`aa63290`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/aa63290a5827cc1d7215b09fa8354e5a825f7710))
- Send the texts of one frame to a bitmap together (mateo-m/mkxp-z-apple-mobile#111) ([`9e995b9`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/9e995b9700848abe361a4dcd2c6b9c222b58c6e0))

## 0.12.0 - 2026-11-19

### Features

- Lower the minimum to iOS 17 and macOS 14 (#302) ([`0327e29`](https://github.com/mateo-m/empo-app/commit/0327e29502770eb35d8117dc47223a945bb78bd5))

## 0.11.5 - 2026-11-19

### Bug Fixes

- Do not count a pause as a frame in Graphics.average_frame_rate (mateo-m/mkxp-z-apple-mobile#94) ([`4c40325`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/4c40325818855323ddf5968621a4eb83db4a9e3f))
- Stop the engine clock while a pause, a game dialog, or a pause request is open (mateo-m/mkxp-z-apple-mobile#95) ([`8a06d66`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/8a06d66bf865dfcbdcb0979881cd94eb592275ba))
- Repair sound names that the old Ruby 1.8 sweep broke in saves (mateo-m/mkxp-z-apple-mobile#96) ([`81a9aea`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/81a9aea1ddb6447bb9725564ba8e1134e5c9d3a2))
- Repair broken sound names before a save (mateo-m/mkxp-z-apple-mobile#98) ([`4cfab3f`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/4cfab3f57d4386efd0031d9e29abed092e9fe8bf))

### Features

- Report save repairs and tag game errors that follow a save load (#300) ([`4bcd660`](https://github.com/mateo-m/empo-app/commit/4bcd660f674ba3b65eca8b766337bb34b1d4c7f5))

### Other

- Update the core and ANGLE pins (#297) ([`619c88c`](https://github.com/mateo-m/empo-app/commit/619c88c153411c767bc4dad28a96065d315c5fa9))
- Update the core and ANGLE pins (#298) ([`21cae64`](https://github.com/mateo-m/empo-app/commit/21cae64fdf8f85aeee4ef008a5672411e3429919))
- Update the core and ANGLE pins (#299) ([`9d38430`](https://github.com/mateo-m/empo-app/commit/9d38430cbcc477a87c8e07ad6c551dd6ccda6869))
- Update the core and ANGLE pins (#301) ([`8cbce0b`](https://github.com/mateo-m/empo-app/commit/8cbce0bd4e2ef9f475bd6e0ff00c43cf5d1cf7f4))

## 0.11.4 - 2026-11-18

### Bug Fixes

- Drop the crash reports of other apps in LiveContainer (#295) ([`c81060d`](https://github.com/mateo-m/empo-app/commit/c81060de19836d16690bab7cdd8756c5135954a8))
- Title game errors by the error and its message (#296) ([`074c889`](https://github.com/mateo-m/empo-app/commit/074c889392fa361f46801fbe18d808bdb3c73432))

## 0.11.3 - 2026-11-17

### Bug Fixes

- Remove the crash mark while a game is paused in the library (#287) ([`9dcc223`](https://github.com/mateo-m/empo-app/commit/9dcc22321a8f9a67a3f5501f8672d714c917a04a))
- Remove the crash mark while a game error shows (#289) ([`e6da44f`](https://github.com/mateo-m/empo-app/commit/e6da44f40871ba5b13ca879cce436cf5e597d66d))
- Read the cheat menu key through the native input (mateo-m/mkxp-z-apple-mobile#92) ([`f6957df`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/f6957df53c074f8d33e91159461b89e76daa863e))
- An empty path names no file or folder (mateo-m/mkxp-z-apple-mobile#93) ([`ed4f295`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/ed4f295785e3c6b8b09ca845ec50bd3e18acb977))

### Documentation

- Name the native key read in the cheat key comment (#288) ([`1a56242`](https://github.com/mateo-m/empo-app/commit/1a56242f493560796dadd853aa287872e953a5b8))

### Features

- Send the iOS crash reports of Empo to Sentry (#290) ([`60d444c`](https://github.com/mateo-m/empo-app/commit/60d444c58c46f1316956a58255adc91ec87cdb30))

### Other

- Update the core and ANGLE pins (#293) ([`a08a2ce`](https://github.com/mateo-m/empo-app/commit/a08a2cebaa014d7a77bf11f890873c2b786c94c0))

## 0.11.2 - 2026-11-16

### Bug Fixes

- Read the scripts that mkxp.json names for the ruby choice (#282) ([`feaf64f`](https://github.com/mateo-m/empo-app/commit/feaf64fce826646aeb2028cd8d8214b2554962a6))
- Group game errors by the line that names the error (#284) ([`1eb60bd`](https://github.com/mateo-m/empo-app/commit/1eb60bdc46f3b363411c63577e87d3d4c22799fc))
- Skip ruby 1.9 calls under the zeus81 vxace check (#285) ([`f36f1ca`](https://github.com/mateo-m/empo-app/commit/f36f1ca680b5e14ab79bea512fb0320f4e417cf2))
- Close Get Items when the Pokemon game has no player yet (mateo-m/mkxp-z-apple-mobile#78) ([`4a1fd4e`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/4a1fd4e778ee87ff2c26cf0a0e7d88cd8b9bf643))
- Give the screen size, window rect, work area and command line that full-screen scripts read (mateo-m/mkxp-z-apple-mobile#79) ([`86b4171`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/86b4171f24338ec9fdc4a0f8ec80e8ff3dea7bca))
- Answer the A and W names of the work area and command line calls (mateo-m/mkxp-z-apple-mobile#82) ([`e3e5fe0`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/e3e5fe0fbceb41e7030c31083350feae859d7fd5))
- End a Ruby 1.8 open path at its first NUL, like RGSS1 (mateo-m/mkxp-z-apple-mobile#80) ([`688478b`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/688478b94aeb14afd5a59f214079d37b0233bb76))
- Stop the lazy sweep from freeing a clone and what it holds (mateo-m/mkxp-z-apple-mobile#81) ([`d6d327c`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/d6d327c1195ec288a0a18b2d0aaa4dc17c6d35cd))
- Open the audio device only while the app is in the foreground (mateo-m/mkxp-z-apple-mobile#83) ([`360395d`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/360395dd5a278075a4147377b1421127b416e31f))
- Write the Pokemon Essentials marker on Ruby 1.8 (mateo-m/mkxp-z-apple-mobile#85) ([`90479d8`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/90479d8903c658b88d346209be433a20f8cb6818))
- Raise for Dir.chdir(nil) and Dir.chdir(""), like RGSS (mateo-m/mkxp-z-apple-mobile#84) ([`be09143`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/be09143451436c1dbd47b64ea5be1e852ccf2611))
- Wait for iOS to allow sound before the game starts (mateo-m/mkxp-z-apple-mobile#87) ([`18a4fbc`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/18a4fbc0dec66124f8095e44fa7b0c62fcd096aa))
- Report the RPG Maker RUBY_VERSION on Ruby 1.8 and 1.9 (mateo-m/mkxp-z-apple-mobile#88) ([`782592e`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/782592e327241a68e9b110e2c50d016e35387822))
- Write the Windows file for Bitmap#save_to_file (mateo-m/mkxp-z-apple-mobile#90) ([`76b129b`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/76b129b36ffd420bc011fe37e39e72476fa888e5))
- Find files and folders whatever the case of their names (mateo-m/mkxp-z-apple-mobile#91) ([`95fe94b`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/95fe94b809aa10e9a0c4a80bfeed5d7ab32c1c57))

### Chores

- Block force unwraps, force tries and force casts (#280) ([`ae94f94`](https://github.com/mateo-m/empo-app/commit/ae94f94550dd71fa7994a55cdfbe73178fdd8aa1))
- Fix the SwiftLint findings of the skipped files (#281) ([`eb4738f`](https://github.com/mateo-m/empo-app/commit/eb4738f13a45ac3e79729a07acc1222f90553b9a))

### Other

- Update the core and ANGLE pins (#286) ([`8ccc6f4`](https://github.com/mateo-m/empo-app/commit/8ccc6f47935d95e1da712dbcaf695773ee07ba72))

## 0.11.1 - 2026-11-12

### Bug Fixes

- Close the state bugs in the player, library, saves, and backups (#254) ([`df0c3fa`](https://github.com/mateo-m/empo-app/commit/df0c3fa3626491e9a903e99209bbca25b010560a))
- A controller button save keeps a controls file that Empo cannot read (#270) ([`dee9087`](https://github.com/mateo-m/empo-app/commit/dee90872791f12a14eeba5a289c95ca4d9c1a2e7))
- Stop restore, package, and sync paths from losing saves and settings (#256) ([`2343861`](https://github.com/mateo-m/empo-app/commit/2343861a85b105e17e7a053d1bcfdaaf7659e557))
- Stop app backup paths from losing saves, settings, and sign-ins (#261) ([`ddf264d`](https://github.com/mateo-m/empo-app/commit/ddf264d01c6a33aa8ea2f96f833a8da2e2fee93b))
- Show the in-game keyboard toggle on the Mac (#271) ([`5064665`](https://github.com/mateo-m/empo-app/commit/506466550ac862c05892987e0f9cf6eb5d4a4490))
- Keep an old setting that the controls import cannot read (#272) ([`507fb15`](https://github.com/mateo-m/empo-app/commit/507fb1519fb9cef312b4466c76b7ef405a8d1d30))
- Find a file in another case with the path cache off (mateo-m/mkxp-z-apple-mobile#74) ([`0f9b62d`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/0f9b62d634b088580eb426814f1f85edfef38287))
- A save that fails half way in Pokémon Insurgence (mateo-m/mkxp-z-apple-mobile#73) ([`62b418b`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/62b418b2dd24ee39612b2c925e387ff7b128d244))
- A save that fails half way in Pokémon Insurgence (mateo-m/mkxp-z-apple-mobile#73) ([`8c923c3`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/8c923c3e52d283a0e026d120d78c1d0538440a13))
- A name screen without a letter grid uses typing mode (mateo-m/mkxp-z-apple-mobile#75) ([`6facf0b`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/6facf0b41363bb7da91ea72a752de5b84e2743d7))
- Keep the last save when a save stops half way (mateo-m/mkxp-z-apple-mobile#76) ([`8b83c58`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/8b83c5899a1308178478a9962613f1d421502228))
- Hide the temp file from Dir objects and drop it when a thread stops (mateo-m/mkxp-z-apple-mobile#77) ([`d26bd02`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/d26bd02c22a06a453a593840d596ca72a0877cbd))

### Features

- Send game and server errors to Sentry (#266) ([`e7a54c6`](https://github.com/mateo-m/empo-app/commit/e7a54c6d5d28f990bd3c68aa7faacce301799518))

### Other

- Update the core pin to v17 (#276) ([`54f0113`](https://github.com/mateo-m/empo-app/commit/54f011359914c93b0c42501fbe0d7727aa196175))

### Refactor

- Make GameCore.h the only core contract and generate the rest (#267) ([`c8a72fb`](https://github.com/mateo-m/empo-app/commit/c8a72fb5203bb71e765314c23b258704d86efcf2))
- One limits table, one layout model, and one profile chain (#268) ([`a748e05`](https://github.com/mateo-m/empo-app/commit/a748e059e8bf56710f5b7e5190fcfccf47b84fa0))
- One layout conversion, one key window owner, and no global game keys (#269) ([`7a3d5d9`](https://github.com/mateo-m/empo-app/commit/7a3d5d920296e68d5cca8e77467222d347ab2d2d))
- Delete unused flags, constants, and test-only functions (#257) ([`281b076`](https://github.com/mateo-m/empo-app/commit/281b0763dbdcd6f84d854431adbe6e98b3b99038))
- Share one copy of each provider helper (#258) ([`578e5c3`](https://github.com/mateo-m/empo-app/commit/578e5c3d2d9da6dbf3ce1918957b187121631dae))
- Share the JSON setup, the error map, and the stop lines (#259) ([`a36e719`](https://github.com/mateo-m/empo-app/commit/a36e719220b38be1068eb3629521c13c95bfd570))

### Release

- Write a 12-character commit id so the release check can read it (#277) ([`3b9c33f`](https://github.com/mateo-m/empo-app/commit/3b9c33fb4abf5d8c8e8a492b970f699b316bd6cf))

## 0.11.0 - 2026-11-07

### Bug Fixes

- Move sheet actions into the iPhone Duo side column (#237) ([`7925256`](https://github.com/mateo-m/empo-app/commit/7925256f8b74bbdd6ab7657c36799b6a242e3f38))
- Keep the backup and layout profile rows in text colors, not brand orange (#240) ([`41ee259`](https://github.com/mateo-m/empo-app/commit/41ee259bb9e8ccafdff8d3a9c67de84074659319))
- Keep an imported game from reaching files outside its folder (#246) ([`9d8e4dc`](https://github.com/mateo-m/empo-app/commit/9d8e4dc2160bc2fe8b3ca3c2030f3f3edd3ce8ec))
- Finish the Patreon sign-in with a call that the app signs (#247) ([`0ece416`](https://github.com/mateo-m/empo-app/commit/0ece41677e30cdea90a15e7e073b8c63db1208b3))
- The black screen after PikaTaxi in Pokémon Insurgence (mateo-m/mkxp-z-apple-mobile#70) ([`b4148a6`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/b4148a6d208739eb598d74fffcc50c60727701a2))
- Find a file written after launch when an older file has the same name (mateo-m/mkxp-z-apple-mobile#69) ([`aac5fa4`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/aac5fa41168f3d8311cacedd4528bfe08be4d8df))
- Track the main branch of litergss2 (mateo-m/psdk-apple-mobile#7) ([`63dce27`](https://github.com/mateo-m/psdk-apple-mobile/commit/63dce272c6d09fa98e0d67952152e1e216a305ab))

### CI

- Run pull requests on GitHub Macs with a build cache (#248) ([`34e3440`](https://github.com/mateo-m/empo-app/commit/34e3440120c3637402d0005056ffd3b0a5d698e1))

### Chores

- Update AppAuth, swift-crypto, SDL, and web tools (#242) ([`62b6c6a`](https://github.com/mateo-m/empo-app/commit/62b6c6a1c8077dab1c3dda20156913cb6abea48f))
- Bump version to 0.11.0 (build 825) ([`7fd87d5`](https://github.com/mateo-m/empo-app/commit/7fd87d5066700937102450a4790bf082cfac98df))

### Documentation

- Add Backups and Empo Plus pages and fix the Patreon links (#250) ([`522073e`](https://github.com/mateo-m/empo-app/commit/522073e9405ccaa9c1fcdc8fe01fa1de594105fd))

### Features

- Give games the Empo version in $userAgentVersion (#226) ([`eba5906`](https://github.com/mateo-m/empo-app/commit/eba5906fccaa5c8ecc20aeb5dc7c9cacee0a78c0))
- Add a setting to respect silent mode (#233) ([`1e58b18`](https://github.com/mateo-m/empo-app/commit/1e58b1886e99801db5e91a1e220693c29137d90d))
- Let players import a sound set for MIDI music (#234) ([`c0def1a`](https://github.com/mateo-m/empo-app/commit/c0def1a113283528a3cc9420480a10438e7c6050))
- Pick a MIDI sound set for each game (#236) ([`49e2c35`](https://github.com/mateo-m/empo-app/commit/49e2c359b45ccd28472cff6f1de308d789a73daa))
- Back up saves and games to iCloud Drive, Dropbox, and Google Drive (#189) ([`9239a49`](https://github.com/mateo-m/empo-app/commit/9239a49d0f4757f8cc41310e4b3da26b4b9ae4c6))
- Announce backups, MIDI music, and silent mode in What's new (#241) ([`acfb014`](https://github.com/mateo-m/empo-app/commit/acfb0148d2db912e027b2422ae31b9271c778ae4))
- Give games the launcher version in $userAgentVersion (mateo-m/mkxp-z-apple-mobile#66) ([`983c900`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/983c9005aec7043b58f4e0930f016b41689a84ea))
- Play MIDI with a static FluidSynth and a bundled SoundFont (mateo-m/mkxp-z-apple-mobile#68) ([`36871c6`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/36871c6ab320f64acd7f2492c8efa95ece4828c0))

### Other

- Update the core and ANGLE pins (#243) ([`3481c65`](https://github.com/mateo-m/empo-app/commit/3481c650b1fea0829ad7742bcb189995106beb15))

### Refactor

- Reorganize What's new (#249) ([`bf002a6`](https://github.com/mateo-m/empo-app/commit/bf002a6ea6bf4e2363c0a5827b0b6c1e9e6dff8d))

## 0.10.4 - 2026-11-03

### Features

- Read controllers through SDL and set up unknown ones in settings (#228) ([`4570493`](https://github.com/mateo-m/empo-app/commit/4570493337778aae4c0fc0093498ecc6e2a9f734))

## 0.10.3 - 2026-11-02

### Features

- Give PSDK games $userAgent and $empo (#225) ([`793820f`](https://github.com/mateo-m/empo-app/commit/793820fc08a0b3a3754450a65d52f7db76608222))
- Map controller buttons in the Mac app (#227) ([`9a24783`](https://github.com/mateo-m/empo-app/commit/9a247830671f8c27730675643b41096fa8492785))

## 0.10.2 - 2026-11-01

### Bug Fixes

- Let Empo Player open game cores so games start again (#223) ([`a6c1bab`](https://github.com/mateo-m/empo-app/commit/a6c1bab0d3a971e34df984863e47319e731e8c48))

## 0.10.1 - 2026-11-01

### Chores

- Update mimalloc to v3.6.1 (#222) ([`099d3ce`](https://github.com/mateo-m/empo-app/commit/099d3ce5e65b64c78ad035ab7a5b664a948a5e0d))

## 0.10.0 - 2026-11-01

### Bug Fixes

- Prepare for App Store review (#217) ([`18c3b0b`](https://github.com/mateo-m/empo-app/commit/18c3b0bbab59cd65453b328b142141ac16dca8d9))
- Build ruby 3.1 without getattrlist and fgetattrlist (mateo-m/mkxp-z-apple-mobile#64) ([`6aabcc0`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/6aabcc09b574f60fe6c4332bbadcc3a0de4c892c))
- Build ruby without getattrlist and fgetattrlist (mateo-m/psdk-apple-mobile#4) ([`c0e14e6`](https://github.com/mateo-m/psdk-apple-mobile/commit/c0e14e64691123d3993f284f3f9872924fc79189))

### Features

- MacOS support (#218) ([`18dc25e`](https://github.com/mateo-m/empo-app/commit/18dc25e63ce27a4e94d6c921042bc4a9c757b2ce))
- Build the engine for the Mac (mateo-m/mkxp-z-apple-mobile#65) ([`5728f4e`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/5728f4ec10c9617de5a5aeef1b80ae60f367f196))
- Build and release the core for macOS (mateo-m/mvmz-apple-mobile#2) ([`529a804`](https://github.com/mateo-m/mvmz-apple-mobile/commit/529a804f400bd4518cd45a94dbe5a8d9788dfb70))
- Build the core for the Mac and ship it in the release (mateo-m/psdk-apple-mobile#5) ([`9ffb79a`](https://github.com/mateo-m/psdk-apple-mobile/commit/9ffb79ac2d373cef24fce1675b48949a81737451))

## 0.9.1 - 2026-10-31

### Release

- Leave quit and switch games out of the release so SideStore and AltStore can install it (#216) ([`117e0e0`](https://github.com/mateo-m/empo-app/commit/117e0e025149521a8961439a3083894368b732f7))

## 0.9.0 - 2026-10-31

### Bug Fixes

- Adopt the UIScene life cycle in the test host for the iOS 27 SDK (#210) ([`22ca557`](https://github.com/mateo-m/empo-app/commit/22ca55742d760223d5630b6f2c88df6412b41dde))
- Keep the sheet title and footer in place while the content scrolls (#211) ([`03d8364`](https://github.com/mateo-m/empo-app/commit/03d8364b5adf0ba9166f551f3d0de8f34523fef4))
- Put the iPhone Duo strip buttons under the Wi-Fi icon (#212) ([`4d63247`](https://github.com/mateo-m/empo-app/commit/4d632473839d4ec35d71ceee84b3ba19a105a72b))
- The language menu crash at the start of Pokémon GS Vitro (mateo-m/mkxp-z-apple-mobile#63) ([`4a324d5`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/4a324d584d84b75526b28b24188e77602f6bb734))

### Features

- Put the toolbar buttons in the iPhone Duo side strip (#209) ([`4f56ca3`](https://github.com/mateo-m/empo-app/commit/4f56ca36b19062786288e8e88dd2d97a0249f5b9))
- Run each Ruby game in its own process behind an experimental setting (#173) ([`1af1076`](https://github.com/mateo-m/empo-app/commit/1af107693e23eac6b747455a5f65a181ed4f244e))
- Announce quit and switch games in What's new, with a button to the setting (#214) ([`8827c80`](https://github.com/mateo-m/empo-app/commit/8827c802e7953a5ae0faa0d6d8134c20aa7a3728))

## 0.8.1 - 2026-10-24

### Bug Fixes

- Stop the launch freeze and the wrong button margins on iPhone Duo (#207) ([`4e6f4a1`](https://github.com/mateo-m/empo-app/commit/4e6f4a1db2b117ee533a1cba3e8bf9996a607770))

### Features

- Announce iPhone Duo support in What's new (#208) ([`10fc6b8`](https://github.com/mateo-m/empo-app/commit/10fc6b8a838030c60cb67041ca9f439fd4f7def0))

## 0.8.0 - 2026-10-21

### Features

- Translate Empo into 9 languages, with a language picker in settings (#205) ([`6487f62`](https://github.com/mateo-m/empo-app/commit/6487f6223d5361b56026e707fe947ad6c1f4dc53))
- Announce the new languages in What's new (#206) ([`5b5dedd`](https://github.com/mateo-m/empo-app/commit/5b5dedd0abc5e6137f9b255e53840eff1e2f24b6))

### Release

- Give AltStore the release notes as plain text (#204) ([`f351fd8`](https://github.com/mateo-m/empo-app/commit/f351fd895c89dbefac1dca324ba43005a5344056))

## 0.7.4 - 2026-10-20

### Bug Fixes

- List every bundled library under open-source licenses ([`7df1916`](https://github.com/mateo-m/empo-app/commit/7df1916ad2856acad140d613a05ba59f31f6c243))
- White flashes after the Primal Kyogre fight in Pokémon Re:Union (mateo-m/mkxp-z-apple-mobile#61) ([`68efcd3`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/68efcd36c2e8fc53386bbcfdd0b65ad0f9149729))
- Load the m4a sounds of mv games on the simulator (mateo-m/mvmz-apple-mobile#1) ([`c7917c8`](https://github.com/mateo-m/mvmz-apple-mobile/commit/c7917c89adfbb18fd2833fac09b7cd5be7691ad9))

### Chores

- Move to GPLv3 with additional terms for credit and origin ([`9ef0454`](https://github.com/mateo-m/empo-app/commit/9ef0454a91f37d41602f47c72a722768cd1603ce))
- Add license headers to source files ([`820f2af`](https://github.com/mateo-m/empo-app/commit/820f2af8009f059cde9fe15afaf614faba9623f0))
- Use mkxp engine v7, PSDK core v2, and MV/MZ core v2 ([`26d157f`](https://github.com/mateo-m/empo-app/commit/26d157f29df805a711cd648564359b2daf071e54))
- Sign the app as Mateo, not Grid ([`2e9116f`](https://github.com/mateo-m/empo-app/commit/2e9116f81c4b78f7d33f6f2862eaa2119c4706c6))

### Features

- Read the engine license notices from each bundled core ([`bc475e8`](https://github.com/mateo-m/empo-app/commit/bc475e84ce5c0d5c8566a32e212c5b0248a98b2f))
- Ship licenses.json with the notices of each bundled library ([`6d6c5ba`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/6d6c5baa5d63f5502e2551768d9693ff571ab055))
- Ship licenses.json with the notices of each bundled library ([`64f0e22`](https://github.com/mateo-m/mvmz-apple-mobile/commit/64f0e22c65521ae0ac6c6945e2d4fca46096debb))
- Fade single map tiles for project renaissance (mateo-m/psdk-apple-mobile#2) ([`2555223`](https://github.com/mateo-m/psdk-apple-mobile/commit/25552239c682446ff1b28e353f76cddd1b1b74f3))
- Ship licenses.json with the notices of each bundled library ([`bd422fc`](https://github.com/mateo-m/psdk-apple-mobile/commit/bd422fc89872b1de88292abff8669e544a76a8c2))

## 0.7.3 - 2026-10-16

### Bug Fixes

- Fast-forward in Pokémon Re:Union and Rejuvenation (mateo-m/mkxp-z-apple-mobile#58) ([`7399328`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/73993288c71c109338f44f9a8d1ff09df2d697b3))
- Games that sometimes started on a black screen, such as A Day and a Night (mateo-m/mkxp-z-apple-mobile#52) ([`0efdcba`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/0efdcba7459c9d2019c7fdce8da7628fdd2d71b9))
- Downloads and "Regalo Misterioso" in Essentials BES games, such as Pokémon GS Vitro (mateo-m/mkxp-z-apple-mobile#50) ([`980dfae`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/980dfaea30e29b5fe6c625d6d27fa05b7fcf1889))

## 0.7.2 - 2026-10-08

### Bug Fixes

- Capital letters in Insurgence and the plugin scan for Tectonic (#193) ([`974d829`](https://github.com/mateo-m/empo-app/commit/974d829862aef8ecc9638f42c8d54313191ad936))
- Keep centered titles and messages within 2/3 of the screen width (#194) ([`54b9995`](https://github.com/mateo-m/empo-app/commit/54b9995671138b582d8b968371a89a937e764abc))
- Crashes and silent music in 7 reported games (mateo-m/mkxp-z-apple-mobile#57) ([`08dcb54`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/08dcb540d81c567f012a1f85208e987c5d0dbe15))
- Convert text in the win32 stand-ins, and boot Almost Heroic (mateo-m/mkxp-z-apple-mobile#56) ([`56da3fa`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/56da3fa070cf84f2775a7e80e8fc43c3d11d2b28))
- Draw animated autotiles again on maps over 100 tiles (mateo-m/mkxp-z-apple-mobile#53) ([`08da2c0`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/08da2c0e335b21573b3a6e8abc1ecc901950e2ca))

### Chores

- Use engine v5 (#197) ([`9f3d090`](https://github.com/mateo-m/empo-app/commit/9f3d09096890d04863c3ac67e2cbcb7ab22bc35e))

### Features

- Show the game's engine and core in game info (#196) ([`cd00d1e`](https://github.com/mateo-m/empo-app/commit/cd00d1ee1bb86543f7931a98597f531ace1e680f))

### Performance

- Sweep in small steps, and stop lowercasing whole folders on a lookup miss (mateo-m/mkxp-z-apple-mobile#55) ([`69c7baf`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/69c7baf102cadff60bff4d0cd71a49988c442169))

## 0.7.1 - 2026-10-06

### Highlights

- Add the rpg maker mv and mz core and one psdk core for each ruby (#159) ([`619732a`](https://github.com/mateo-m/empo-app/commit/619732adafd6a53de0a061a9eb448389d86b9272))
- Run xp games that call ruby 1.9 methods on ruby 3.1 (#172) ([`d2542c7`](https://github.com/mateo-m/empo-app/commit/d2542c7d5418074985a5e3c48f28df90df91cc8f))

### Bug Fixes

- Stop the what's new text from sliding and move the changes link under continue (#157) ([`80e9089`](https://github.com/mateo-m/empo-app/commit/80e9089f89228cf40c9f3cd1b2d6995c5300895c))
- Make the binding picker rows buttons (#163) ([`70701bf`](https://github.com/mateo-m/empo-app/commit/70701bfc845c004842f78d0771614f6a9923900e))
- Wait for the crash alert before the test autostart (#165) ([`4c7ad45`](https://github.com/mateo-m/empo-app/commit/4c7ad45898bedfe358cec30b776bf80f83ab3798))
- Reset fast forward and cheats when a new game starts (#167) ([`720cca3`](https://github.com/mateo-m/empo-app/commit/720cca3057b96708daca17691d26a1fd646f43aa))
- Ignore modern ruby tokens in comments and strings (#183) ([`8af7dab`](https://github.com/mateo-m/empo-app/commit/8af7daba6eae30a4cfc0a32893805cc83c0835a8))
- Measure the frame rate when a frame draws, not when the app reads it (#177) ([`8d7f49d`](https://github.com/mateo-m/empo-app/commit/8d7f49df80a8ac29783c5ec4f18795d9a7b336b1))
- Use one empty library text that fits every game type (#184) ([`eccb13e`](https://github.com/mateo-m/empo-app/commit/eccb13e26ca576dbb8b128e9a2fd3c529f170178))
- Fix the layout of the continue card, the sheets, and the loading screen (#176) ([`02c33c1`](https://github.com/mateo-m/empo-app/commit/02c33c1cd5dbf9568291af4715524fe1920ce1cf))
- Read Vinemon scripts and send 0 for the desktop window size (#175) ([`6c8da5d`](https://github.com/mateo-m/empo-app/commit/6c8da5df5018dbb60c5b4a4f8b16cf76bb40e2e2))
- Scan the scripts again when a file that the scan reads changes (#178) ([`1996f19`](https://github.com/mateo-m/empo-app/commit/1996f1943cbcbb6195ba2fc2c21bb762cad7e8f9))
- Take the temp folder from TMPDIR (mateo-m/mkxp-z-apple-mobile#48) ([`d7b38fd`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/d7b38fd7acd421eb750d1987f751a825b2359794))

### Documentation

- Update the notes to match the code and merge the sheet rules into the design system (#156) ([`62a2186`](https://github.com/mateo-m/empo-app/commit/62a2186c627641053dd7c104ed917f5ff60b8b20))

### Features

- Announce MV and MZ games and send the same items to AltStore (#188) ([`4ad959e`](https://github.com/mateo-m/empo-app/commit/4ad959efc4a14cbdd49c6575037c0e58620ae59f))
- Take per-game settings as text and add the neutral core calls (mateo-m/mkxp-z-apple-mobile#46) ([`fc19ea9`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/fc19ea92b862fb09bf758d43bb1c209f5c0e9467))

### Other

- Wrap the engine release from mkxp-z-apple-mobile (#164) ([`90e18c1`](https://github.com/mateo-m/empo-app/commit/90e18c1161f92a1ddf5ef8b97d15fdeeb51464bb))

### Refactor

- Wrap the psdk-apple-mobile core release (#161) ([`36f0fcb`](https://github.com/mateo-m/empo-app/commit/36f0fcb23bcfc593b4e9a219a36e59e12355ef0c))
- Wrap the core from mvmz-apple-mobile (#162) ([`29173bd`](https://github.com/mateo-m/empo-app/commit/29173bd61a06ca2f359eedd75897877865baa0bf))
- Give each core wrapper its own folder (#166) ([`331a73a`](https://github.com/mateo-m/empo-app/commit/331a73aaa9363fbd76e99b30399c1300fbab37e8))
- Make GameCore.h the one contract every core implements (#168) ([`716cffb`](https://github.com/mateo-m/empo-app/commit/716cffb517fd42ca5080c48454eb74e90b60a861))
- Keep every engine's names and formats out of GameCore.h (#169) ([`7816554`](https://github.com/mateo-m/empo-app/commit/781655477b5310275e2b2d88f6a6a49bc585210d))
- Keep shared display settings out of mkxp.json (#170) ([`bb0c87b`](https://github.com/mateo-m/empo-app/commit/bb0c87b936d50555253004d87354602f64943e3f))
- Let each core name its shared save folder (#171) ([`11103c6`](https://github.com/mateo-m/empo-app/commit/11103c64c0cb49aaca97d5dbaed9ed903eb9b3ec))

## 0.7.0 - 2026-09-23

### Highlights

- Run PSDK games next to RPG Maker games (#150) ([`2a9eb75`](https://github.com/mateo-m/empo-app/commit/2a9eb7533ef0e6db5aab27f55537ec18f5a1be51))

### Features

- Disable fast forward bindings for a game that has fast forward off (#149) ([`ab1f074`](https://github.com/mateo-m/empo-app/commit/ab1f0745b0490f3e818a35c6469ca8226c8d8590))
- Show a what's new sheet once after an update (#151) ([`4653ff2`](https://github.com/mateo-m/empo-app/commit/4653ff2affd8918edfc74a139dd83ae516a33365))
- Keep a copy of the last frame put on the screen ([`c27453d`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/c27453df14340ae711349699ca54a149c2aeb0fd))
- Add a process entry so a launcher can open the engine with dlopen ([`e875a32`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/e875a323fe4f03813c7aca6e87b61dcdf5531d7a))

### Bug Fixes

- Name PSDK games next to RPG Maker games (#153) ([`f78e000`](https://github.com/mateo-m/empo-app/commit/f78e000efb192a73dc109c30b03cd569ee91fe14))

## 0.6.10 - 2026-09-16

### Bug Fixes

- Apply the UX writing audit to every user-visible string (#148) ([`225e9ec`](https://github.com/mateo-m/empo-app/commit/225e9ecdcecc38ca3737df2e089ec4c1cd5695ad))
- Read sticks as eight sectors and rebuild controller input on the physical profile ([`d426ed8`](https://github.com/mateo-m/empo-app/commit/d426ed82cb6452bcb3512627d7328dbe01d3c7ae))
- Keep taps on a presented sheet out of the game view ([`cca37b6`](https://github.com/mateo-m/empo-app/commit/cca37b6d84d83fe4c6847fa4fce42d6dc5c30ca9))
- Count only session logs against the per-game log limit ([`9ddad9d`](https://github.com/mateo-m/empo-app/commit/9ddad9ddbb5502a50223ea84d7dcefcd0f295d4f))

### Other

- Add the EmpoTests target with controller input manager tests ([`002ba85`](https://github.com/mateo-m/empo-app/commit/002ba851dc6de8e4eefd3c5d41728cee95491799))
- Let UI tests drive a virtual pad and ignore the simulator gamepad ([`9e5a887`](https://github.com/mateo-m/empo-app/commit/9e5a887b1e2212d7131443f74d227d943e06dbf2))

## 0.6.9 - 2026-09-12

### Bug Fixes

- Compare unpacked bytes with fixtures instead of CryptoKit hashes ([`d03fcce`](https://github.com/mateo-m/empo-app/commit/d03fccef8acc5dc65fcb09ec6a537d9e7043c2cb))
- Read the async mouse buttons from the event thread state (mateo-m/mkxp-z-apple-mobile#42) ([`eb54625`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/eb546254120ad266d19b3d9766375ffa0eeef352))

### Chores

- Pick up the pointer injection bridge and the async mouse fix (#147) ([`ea7385b`](https://github.com/mateo-m/empo-app/commit/ea7385b80b05e3df70dff77a4df903c4787d5697))

### Features

- Unpack games packed with Enigma Virtual Box ([`7332eff`](https://github.com/mateo-m/empo-app/commit/7332effd6f384d95719121c70dbd69e8bca250ba))
- Add mkxp_injectPointerEvent for host driven mouse input (mateo-m/mkxp-z-apple-mobile#43) ([`12ae8b5`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/12ae8b574d588850535f24763f12363744702d19))

## 0.6.8 - 2026-09-08

### Bug Fixes

- Declare the OpenSSL encryption in Info.plist ([`a34a694`](https://github.com/mateo-m/empo-app/commit/a34a694a574ff05787aebf14955350a745828599))
- Link the settings to the site privacy policy and terms ([`561bcd6`](https://github.com/mateo-m/empo-app/commit/561bcd66b2819954b6f875eead698a634844d647))
- Run RGSS2 games on Ruby 1.8 and skip the def stat in the endless-def sniff ([`d846d5d`](https://github.com/mateo-m/empo-app/commit/d846d5d5bbdcd025859a877195887879d29506c6))
- Report substituted Windows fonts as present ([`49f58f4`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/49f58f4a2574641e7b4e6e779a20725d3dbfed83))

### Chores

- Add the GPLv2 license file ([`e1d9fc0`](https://github.com/mateo-m/empo-app/commit/e1d9fc0c6f618da4705a5e20bd627ab513918c80))
- Pin engine-2026-09-08 with the font substitution fix ([`58a316f`](https://github.com/mateo-m/empo-app/commit/58a316f1177de55b9a3edd5db75c92288ddf8757))

### Documentation

- Build the privacy, terms, and support pages from root markdown files ([`9eb43ce`](https://github.com/mateo-m/empo-app/commit/9eb43ceda381cf8f194696a3d3d94acac58d68ef))

### Features

- Add the App Store listing and the review notes ([`2b45040`](https://github.com/mateo-m/empo-app/commit/2b45040a336e93992d8f93adca44e714887913f1))

## 0.6.7 - 2026-09-07

### Bug Fixes

- Pick up the System.mouse_in_window stand-in ([`b86ce86`](https://github.com/mateo-m/empo-app/commit/b86ce86fc2ae2cd937f31cd344c3ba922824409f))
- Run the pre-push guard from a linked worktree ([`9bda6ed`](https://github.com/mateo-m/empo-app/commit/9bda6ed910090a736c855b7a1399db001d88d439))
- Define System.mouse_in_window for Essentials v20 ([`d2bee75`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/d2bee75754193df8b41abb9fbc4da61ff4daf3c9))

### Features

- Rebuild only the engine halves when the dependency inputs match the pin ([`c0126de`](https://github.com/mateo-m/empo-app/commit/c0126de7dadb8607a0ff4755dd1d8a29a6f7fb1e))
- Add the landing page and trim the docs ([`af0181b`](https://github.com/mateo-m/empo-app/commit/af0181b915ab8ebd871df27e943c13a5338274e1))
- Serve the site from empo.mateo.sh ([`59f48ee`](https://github.com/mateo-m/empo-app/commit/59f48ee3008375e85fbf8de6c86a3cfdd5b65d28))
- Add the share card and the open graph tags to the landing page ([`e1c3c40`](https://github.com/mateo-m/empo-app/commit/e1c3c40b5cd10941a8d62c9307363a038c5417f0))

## 0.6.6 - 2026-09-01

### Bug Fixes

- Stop defining legacy methods a run can never call (mateo-m/mkxp-z-apple-mobile#41) ([`4dc3c51`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/4dc3c5139dcf1376adf7c119af653826614aa71f))

### Chores

- Point the submodule at the legacy-method fix ([`6a361f9`](https://github.com/mateo-m/empo-app/commit/6a361f9ddce75147c9900d6b761c087f2d03ad60))
- Revert the submodule bump until the deps rebuild ([`a8afca4`](https://github.com/mateo-m/empo-app/commit/a8afca4db23752c46bcffdd2fce1eb8cfe1c3eee))
- Pin native-2026-09-01 native prebuilts (#142) ([`8af4d14`](https://github.com/mateo-m/empo-app/commit/8af4d144696bf603615c1f0b21074fdb91f64dd6))

## 0.6.5 - 2026-08-31

### Bug Fixes

- Apply touch mouse on resume, mark the keyboard restart-only (#138) ([`3c35ae1`](https://github.com/mateo-m/empo-app/commit/3c35ae1d3be95ffbd93ab0568187ecee2f881d7a))
- Keep the zoom transition through a play session ([`ea246ed`](https://github.com/mateo-m/empo-app/commit/ea246ed67bf654387f6a67267d5b89e6237340dc))
- Bump to the Array#nitems fix for legacy scripts ([`5b4e6fd`](https://github.com/mateo-m/empo-app/commit/5b4e6fd45b283ea5604210109748ed8e3d59e969))
- Reinstate Array#nitems for legacy scripts (mateo-m/mkxp-z-apple-mobile#39) ([`77ec85a`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/77ec85ae69f99e617d9d99083317cb69b001f968))

### Chores

- Let the engine repo own the binding build recipe (#137) ([`4c1e2eb`](https://github.com/mateo-m/empo-app/commit/4c1e2ebebe7c3fef3c77b0fda4edec2ae32e7772))
- Add the Google Search Console verification file ([`fa0679e`](https://github.com/mateo-m/empo-app/commit/fa0679e8dcefe1a634cb2d8b25cde56576ab73b2))
- Move the Search Console verification to the new owner ([`e35021e`](https://github.com/mateo-m/empo-app/commit/e35021e4f8790037cd616a227bdd1ef3c5cd0f85))
- Pin native-2026-08-31 native prebuilts ([`598b816`](https://github.com/mateo-m/empo-app/commit/598b81613d278f93089f551d71e9a3b9ceb9a391))

### Documentation

- Add the privacy policy and the terms of use ([`2cf4356`](https://github.com/mateo-m/empo-app/commit/2cf4356e31a85107ae024328b2527ce115c49ab7))

### Features

- Snap edit-mode drags and sizes to a grid ([`153f3a7`](https://github.com/mateo-m/empo-app/commit/153f3a769e238ef5a9820f58e5288615b4944e6e))

### Other

- Forbid silent skips and empty runs in the Swift suites (#136) ([`52761f7`](https://github.com/mateo-m/empo-app/commit/52761f73d155700245ca98a4a927c11b32fdc323))

### Refactor

- Remove the dead quit paths ([`5281817`](https://github.com/mateo-m/empo-app/commit/52818172db48ae697706f6fd8bb0af46db1b099b))

## 0.6.4 - 2026-08-18

### Bug Fixes

- Run 1.8-era scripts shipped with a Ruby 3 DLL (Realidea) (#135) ([`efcb308`](https://github.com/mateo-m/empo-app/commit/efcb30800c214ab49f90142f53ad914eae6cc88c))
- Match Ruby 1.8 for method-level next and rescue-modifier op-assign (mateo-m/mkxp-z-apple-mobile#36) ([`0b37538`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/0b37538791f336c65fa13b3ef7edbe6502864489))

## 0.6.3 - 2026-08-18

### Bug Fixes

- Rebuild the keyboard toolbar so every key registers (#132) ([`3d71486`](https://github.com/mateo-m/empo-app/commit/3d7148675926241958bcf845602bec9e34351821))
- Pick up probe case folding for games without a path cache (#134) ([`d5bfda0`](https://github.com/mateo-m/empo-app/commit/d5bfda0af016c4d13a7c2a4eaf8b94a7ecb6bf55))
- Fold case in probes when a game turns off the path cache (mateo-m/mkxp-z-apple-mobile#35) ([`7ecf3df`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/7ecf3dfe3b58cccfd1081f8374b0a818b87b830d))
- Keep a game's own Input.update in the chain (mateo-m/mkxp-z-apple-mobile#34) ([`39edf23`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/39edf2350c2546d5b265d5def181245a16173e73))
- Check the packed tilemap stride before drawing (mateo-m/mkxp-z-apple-mobile#32) ([`331afe4`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/331afe4c3fe3e2ec4347a14366b0a24b5cb0b763))

### Chores

- Cleanup (#131) ([`19bd1a1`](https://github.com/mateo-m/empo-app/commit/19bd1a1f2ae656e5365e8b820fb4232ec19c0706))
- Pin engine-2026-08-18 and native-2026-08-18 (#133) ([`060d352`](https://github.com/mateo-m/empo-app/commit/060d3525e3ccb090c8833a9cd03688f4e56cd53b))

## 0.6.2 - 2026-08-17

### Bug Fixes

- Pick up the Essentials mouse release fix (#122) (#127) ([`1b92ecd`](https://github.com/mateo-m/empo-app/commit/1b92ecd2a2f750a3981ef3b97d64e34183d095f0))
- Pick up the whole-file CRLF read fix (#130) ([`c576390`](https://github.com/mateo-m/empo-app/commit/c5763902496990bf0016683946f5c11e3c7a06e7))
- Fold CRLF in the whole-file read helpers (mateo-m/mkxp-z-apple-mobile#30) ([`4fca35a`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/4fca35a4947604ac076cb9337a1403c0162578aa))
- Report a real errno when ws2_32 has no socket layer ([`ab657b7`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/ab657b755f4a9ad12ab1abd3bbd315b9e23968e8))
- Cap a ws2_32 connect at five seconds ([`b3877ee`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/b3877ee9d508f32be7899dbf1e7084b1afe0b157))
- Restore Input.releaseex? for Pokemon Essentials mouse scenes ([`f8aef10`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/f8aef10ef003392e20b685e64efc530f3dcf1196))

### CI

- Gate pull request titles on the commit convention (#124) ([`44740fc`](https://github.com/mateo-m/empo-app/commit/44740fcb60d44daee57994220044c8ebf20de2e4))
- Skip code jobs on docs-only pull requests and gate merges on the whole workflow (#126) ([`010db63`](https://github.com/mateo-m/empo-app/commit/010db639dbd8b734bc5bead2d830c0ecb55068e1))

### Documentation

- Publish the documentation site on GitHub Pages (#125) ([`5993a47`](https://github.com/mateo-m/empo-app/commit/5993a475fa42d6ceeb48efe22b8ebc83ce0f3081))
- Pick up the socket stub comment correction (#129) ([`2cf00dd`](https://github.com/mateo-m/empo-app/commit/2cf00dda6eef37648ee5b107d2702218713095df))

### Features

- Pick up the ws2_32 socket bridge (#128) ([`8e4501c`](https://github.com/mateo-m/empo-app/commit/8e4501c6253ddb302f89475c5e5ea7fceb397327))
- Back the ws2_32 imports with real sockets ([`f002164`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/f002164a4627f514641d399db16b9014c486b35c))

## 0.6.1 - 2026-08-13

### Bug Fixes

- Recover renamed saves and guard the engine recovery (#123) ([`658e9e9`](https://github.com/mateo-m/empo-app/commit/658e9e9b0828d72ce2245a75c18c4f27fbc25fc8))
- Guard the alias-era recovery by directory identity and cwd ([`68c61d1`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/68c61d1d5edd0b10b22f1fb6a03eec40ebdcf486))

## 0.6.0 - 2026-08-11

### Bug Fixes

- Decode CP1252 INI titles and migrate mojibake folders ([`705c421`](https://github.com/mateo-m/empo-app/commit/705c421d3c36432356c8962660ea9814fd003952))
- Pick up the recovery for stranded portable saves (#115) ([`d60545c`](https://github.com/mateo-m/empo-app/commit/d60545cacc977a03a4790bdeef66adcf6d550afe))
- Pick up unlimited tileset sizes (#116) ([`30e552e`](https://github.com/mateo-m/empo-app/commit/30e552e6204bd2c8c85be648ba2ea45f6f385221))
- Stop the legacy method stubs from faking respond_to? (#118) ([`fcd77be`](https://github.com/mateo-m/empo-app/commit/fcd77be3fba4a399c1ff9b37b1f3a1e2ef95fb4a))
- Hide the legacy method stubs from respond_to? when they cannot run (mateo-m/mkxp-z-apple-mobile#29) ([`d166d38`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/d166d38d567d7dbc7c84dc65cea5c13af4f3659b))
- Page oversized tilesets instead of wrapping them ([`f08dd5b`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/f08dd5b6de660b62b6af8519e58705643e9a8f2d))
- Recover stranded portable saves on Save Data access ([`8efc11b`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/8efc11b6ae23802948021ce853a496007e9fa72f))
- Report missing registry keys instead of fake success ([`6eeda21`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/6eeda216ea77f952f24727eec55475f1b14a2f98))
- Keep the include wrap single after an RGSS reset ([`e1f5827`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/e1f5827d175c4026cb911e1a24568b50facc9c92))
- Skip the tilemap wrap patch when the game ships its own ([`ab8ab0c`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/ab8ab0ce9a26de141918c6e04bc41a42739a1a63))
- Drop the second srcOps close on movie start failure ([`2940aba`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/2940aba1d3b5ac76419fb3677e63e6605984138f))
- Close the load_data port when Marshal.load raises ([`7de4961`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/7de496115579ee2deaebb820f4407aaccafc24ac))
- Close the file ops after each GIF bitmap load ([`a643504`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/a64350419bcc760b2d5ebbe3820f086289b5c8c1))
- Let missing PB* constants raise like stock Ruby ([`b01fe10`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/b01fe1055d2b710e9a93289a36f5c227463ac8d1))

### Chores

- Pin native-2026-08-07 native prebuilts ([`7abe0b0`](https://github.com/mateo-m/empo-app/commit/7abe0b076c63829cad397d6a6beead3924d700df))
- Return the native pin to native-2026-08-04-r2 (#112) ([`6cfddc7`](https://github.com/mateo-m/empo-app/commit/6cfddc76467c036ab02f71ae36abe55ceba53ed2))
- Pin engine-2026-08-06 and the native-2026-08-07 prebuilts (#113) ([`562ba12`](https://github.com/mateo-m/empo-app/commit/562ba12eac9f3f9921a1bc596547fc926dcbaa52))
- Pin the preload fix for Essentials constant probes ([`2757abd`](https://github.com/mateo-m/empo-app/commit/2757abd89d0593d1b6dd44f9620f1ca7b0021608))
- Pin the engine file handle leak fixes ([`5f27573`](https://github.com/mateo-m/empo-app/commit/5f27573f96dadafebe5be1666fa9482e0a53b97b))
- Pin the tilemap patch skip for games that wrap tilesets ([`34624c6`](https://github.com/mateo-m/empo-app/commit/34624c684a34d8a7a41995503cefa6bab414f55d))
- Pin native-2026-08-09 native prebuilts ([`e5f24c1`](https://github.com/mateo-m/empo-app/commit/e5f24c15aefb2014a59b27661665e7e17229ce5b))
- Pin native-2026-08-09-r2 native prebuilts ([`8d5d20d`](https://github.com/mateo-m/empo-app/commit/8d5d20dc209ddf51206c94dd1f5306f9c566bd26))

### Features

- Add touch action buttons and one action registry (#107) ([`7e0f217`](https://github.com/mateo-m/empo-app/commit/7e0f2170ca555ff527eb8bbc782b449f4542744a))
- Add a joystick style for the movement control (#108) ([`6aaca4d`](https://github.com/mateo-m/empo-app/commit/6aaca4d75500567cfb0b961d6c731848d4bd940f))
- Add layout profiles (#109) ([`7da566c`](https://github.com/mateo-m/empo-app/commit/7da566c1ead739a477a4363f636b9bfee48a2079))
- Add screen placement in profiles (#110) ([`fe02433`](https://github.com/mateo-m/empo-app/commit/fe02433659d7e1b1d1277cf9eb5dff5df11b0062))
- Bind controllers that reach iOS as a keyboard (#119) ([`6788371`](https://github.com/mateo-m/empo-app/commit/6788371f9e70db785506f110b40cd6bc7fc9bdf5))
- Handle multi-touch on the on-screen controls (#121) ([`074f2cf`](https://github.com/mateo-m/empo-app/commit/074f2cfd44594018b578c8ce5497e92f3ea29fd0))
- Report the true GPU texture limit ([`fd4f673`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/fd4f6730de2a55053ebdb1b6e25120742c411aa2))
- Add a shared host font pool and route font installs into it ([`3bb1446`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/3bb1446152bc873dab44f394378571873ca93b74))
- Add a host viewport region API ([`4fb00f8`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/4fb00f8297076325ff7ba743016da3dae304e964))

## 0.5.0 - 2026-08-04

### Bug Fixes

- Name the swap backup so crash leftovers get swept ([`e474ca7`](https://github.com/mateo-m/empo-app/commit/e474ca783ec74b8e28d1803d8b6ab89946a087f0))
- Update-confirmation copy acknowledges the rest of the batch ([`a48e6a2`](https://github.com/mateo-m/empo-app/commit/a48e6a2d475a85e85f684985b6792623b458662d))
- Harden update swap and close adversarial test findings ([`a540dd7`](https://github.com/mateo-m/empo-app/commit/a540dd7a222a53e87792c33ef706c98fd8672536))
- Close adversarial review findings on update safety ([`a95fbb5`](https://github.com/mateo-m/empo-app/commit/a95fbb5efcfd3e0a20cb33b170ddddfc6f07eefa))
- Harden delete and update flows around shared saves ([`04305f5`](https://github.com/mateo-m/empo-app/commit/04305f510f9f91714254f57da531e51c4fdd233a))
- Harden the container migration and quarantine naming ([`3384094`](https://github.com/mateo-m/empo-app/commit/3384094b9a1e71ff7989cff88ef141db799f7b42))
- Deliver control presses on touch-down via UIKit capture ([`2ab9fd0`](https://github.com/mateo-m/empo-app/commit/2ab9fd0d1da6edaff3d850d162b5a6cd5340f032))
- Disable the touch capture layer in place on edit entry ([`9b0917e`](https://github.com/mateo-m/empo-app/commit/9b0917eb0e6943360a48a93579fe944627cc81b8))
- Show both engine fingerprints in the debug log header ([`8d0323c`](https://github.com/mateo-m/empo-app/commit/8d0323c515df1c6c816caf6b88fef74506f3bf1a))
- Keep archive timestamps on extracted files ([`6399a6b`](https://github.com/mateo-m/empo-app/commit/6399a6bfc61aac74d918f0af53573193e530628d))
- Pick up the postload mixin privacy fix for old Ruby games ([`8e435a8`](https://github.com/mateo-m/empo-app/commit/8e435a875010c74882394e3d719983a0bcb093e3))
- Stop Thread.new from aborting the app in Ruby 1.8 games (#102) ([`3af8b05`](https://github.com/mateo-m/empo-app/commit/3af8b051e8e83f41c9c3671f6116398b3a66ba9a))
- Pick up the Pokemon Essentials sprite, menu, and input fixes (#103) ([`ec7f8a1`](https://github.com/mateo-m/empo-app/commit/ec7f8a1744884558b1ea1cfc42413e9e9e7c1146))
- Let a pinned frame rate win over syncToRefreshrate ([`cb14488`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/cb1448803ac47292a3ea14ee06e61077b6a82425))
- Hold Essentials input triggers until a button is read ([`ef1cd42`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/ef1cd42038a0e0badcf40804f84430a2bd370dd4))
- Fall back to the native capture when snap_to_bitmap yields nothing ([`2846606`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/2846606464680d7ba64612a152c137c37afaec15))
- Settle the Ruby 1.8 stack direction before the VM caches it ([`d90f470`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/d90f4706de3f97b764b46688a9d4774abf6e22ad))
- Pin the Ruby 1.8 stack base so Thread.new cannot abort the process ([`35f2192`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/35f21929fc7446e5fffdbb41b35baad946d3850b))
- Send include and prepend so mixin installs work before Ruby 2.1 ([`e4d667b`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/e4d667b91ab77413fd5fa9b3e4b0e052d9e8dda3))
- Protect the script-error display and emulate Windows CRLF reads (mateo-m/mkxp-z-apple-mobile#28) ([`668375f`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/668375f0263bfc8cfa2d317fd766e81433ff8f4a))
- Scope the disposed-safe getter wrappers to RGSS1 games ([`51b1690`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/51b169059a806300ca732520a81844189140d1a3))
- Retry TLS handshakes with a 1.2 profile when fingerprint filters drop them ([`cbd6845`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/cbd68457e4cd375d5a431ffcf03b0258d5377bf9))
- Route Graphics compat delegates through native snapshots ([`9def212`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/9def212b4f36f31d9c4a8caaf0de3bedbd6e1fed))
- Retry FileTest size probes with the on-disk case ([`e70c0e6`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/e70c0e68579a4deaba6906a31de0432af024fe88))
- Bind the Net::HTTP facade lazily ([`ad86bd3`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/ad86bd3ff563319558e5477b6de213eb59107541))
- Make Win32 stub constants raisable ([`6469ef3`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/6469ef38d0aecfd789b0503a3862ddf14ade1309))
- Make the game folder fully literal; recover stranded saves on access ([`7010127`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/701012720057004df16a95eb88def234a63a9c35))
- Extend case resolution to new files, directories, and UserData ([`5e2165a`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/5e2165a2af997a0c381ba52dbfa66883964532df))
- Resolve on-disk case for write-mode file operations ([`1347268`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/134726816ad6bc9d384a4300dfc0cf43df5fc0ae))
- Load static socket and openssl before game scripts run ([`0195eac`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/0195eac7036aa4f20d138dd99355f0bcf94bf425))
- Resolve every probe, glob, and whole-file API like File.open ([`88e00dc`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/88e00dc635b84fef2ef194a8518befc3bb2f49cf))
- Make the portable save dir literal; migrate alias-era saves ([`7ca3811`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/7ca38118961830ac0b1d48e8ff94f3b4a5488d81))

### CI

- Fail fast when the engine pin does not match the submodule ([`29b5352`](https://github.com/mateo-m/empo-app/commit/29b53523ed8960c769c8a84d2c25bac2818eacf9))

### Chores

- Bump submodule with literal portable Save Data and savefs matrix ([`c8de4fe`](https://github.com/mateo-m/empo-app/commit/c8de4fe8479d308d65f5936bbbec712719d7512d))
- Bump submodule with eager static extension load ([`311eba0`](https://github.com/mateo-m/empo-app/commit/311eba090a5bca47dc9b70db6634d490e9e1661b))
- Bump submodule with write-mode case resolution ([`b680929`](https://github.com/mateo-m/empo-app/commit/b6809293ab4555b5440e5a8327b881e16e0ef6aa))
- Bump submodule with reviewed case resolution ([`8dfe78b`](https://github.com/mateo-m/empo-app/commit/8dfe78b190e447bc9b73ea3bfbab0e8c1af0e46a))
- Bump submodule with fully literal game folder ([`847b803`](https://github.com/mateo-m/empo-app/commit/847b803f0c55f6f6869c148303f9f79bba148068))
- Bump submodule with Daybreak compatibility fixes ([`6dec691`](https://github.com/mateo-m/empo-app/commit/6dec691bba774c4400f4b6215801a126a632f67e))
- Pin the core prebuilt to engine-2026-08-02 ([`cdc34aa`](https://github.com/mateo-m/empo-app/commit/cdc34aa414f1e1350f6a5b62e1e0b87ce2d8daea))
- Bump submodule with the disposed-safe wrapper fix ([`d18be59`](https://github.com/mateo-m/empo-app/commit/d18be594a57c139d7d48a5675086ecbf5b911b74))
- Pin the core prebuilt to engine-2026-08-03 ([`30fb782`](https://github.com/mateo-m/empo-app/commit/30fb78281f3e899a54a51e06633eb0828fb6dc21))
- Pin native-2026-08-03 native prebuilts ([`9a01bdb`](https://github.com/mateo-m/empo-app/commit/9a01bdb9c4bf781485ea5f382a78703264d82709))
- Pin native-2026-08-04 native prebuilts ([`9bd66fc`](https://github.com/mateo-m/empo-app/commit/9bd66fce36113dada08bb130cece0010d15e42f5))
- Pin native-2026-08-04-r2 native prebuilts ([`4039c73`](https://github.com/mateo-m/empo-app/commit/4039c73b238d9838e1c7c5c96d72422722e9167f))

### Documentation

- Describe game-managed writes in the layout comment ([`d5738ad`](https://github.com/mateo-m/empo-app/commit/d5738ad33624530be39d9ca0f98d522d736b9ecb))
- Pick up the RAISETRACE table wording fix ([`f6c677d`](https://github.com/mateo-m/empo-app/commit/f6c677d2ddce2813fd4565072099956323bc73b5))

### Features

- Name game containers after their INI title ([`c5ca5f4`](https://github.com/mateo-m/empo-app/commit/c5ca5f4d65d9537d4b58c71563859a36f28d5782))
- Honor mkxp.json dataPathOrg/dataPathApp ([`fa90f3e`](https://github.com/mateo-m/empo-app/commit/fa90f3ebedd4209b700bf9520d291deff683947f))
- Update installed games in place instead of deleting ([`d86bfe7`](https://github.com/mateo-m/empo-app/commit/d86bfe797640ef707ac1aa3a0a87ada0f4f3df4e))
- Make in-place game updates transactional ([`dc54ef4`](https://github.com/mateo-m/empo-app/commit/dc54ef4ae5a5811520c75d0ada2f6b8e5e0083de))
- Per-game update picker and no silent duplicate imports ([`f48e16b`](https://github.com/mateo-m/empo-app/commit/f48e16b3a73375cee361d617d176b7a8d8c17944))
- Stepped import picker separates adding from updating ([`92a2b29`](https://github.com/mateo-m/empo-app/commit/92a2b2953fe72527b9e27d558d936904c890a2e2))
- Enforce one container per title ([`cc6889f`](https://github.com/mateo-m/empo-app/commit/cc6889f2222d5c963eb44da37b6387d910444481))
- Tell the user when duplicate games are moved ([`c5d547f`](https://github.com/mateo-m/empo-app/commit/c5d547f6a262d5a74c7a4d300502207f4ea90e9e))
- Shared-data resolution, save rescue primitives, and hardened naming ([`e177d1a`](https://github.com/mateo-m/empo-app/commit/e177d1a1b9db29247a0ed45864be4338b5818646))
- Store every game's saves in a shared Data directory ([`f4b99d2`](https://github.com/mateo-m/empo-app/commit/f4b99d2a5aa6bb3a4675148b8c89f82fe3ec4563))
- Resolve d-pad input to cardinals near the center ([`5f8a38d`](https://github.com/mateo-m/empo-app/commit/5f8a38da3c3dfedc9d31db9b99edb752138458a1))
- Protect portable saves and drop identical duplicates in merges ([`e8667f2`](https://github.com/mateo-m/empo-app/commit/e8667f2819e5e3b2861c449e07c85cac0b5e4cc5))
- Rescue portable saves into a Rescued Saves tree ([`2164206`](https://github.com/mateo-m/empo-app/commit/216420635049dacc2db2e836e826067220840919))
- Keep game cards visible while a delete runs ([`820378e`](https://github.com/mateo-m/empo-app/commit/820378e9bd79ff7a3acc931f2cd030310cefde48))
- Restore rescued saves on import and rework the delete alerts ([`0eedf25`](https://github.com/mateo-m/empo-app/commit/0eedf254be8c0ad50f3b9eab7a7adefe494ab52c))
- Pick up RAISETRACE dumps for silently-swallowed script errors ([`9dfa9ec`](https://github.com/mateo-m/empo-app/commit/9dfa9ececa61e81b04af80bbcb261ce2bb8e9e07))
- Scale the FPS graph to the game's frame cap and drop the VSync toggle (#104) ([`6d84afa`](https://github.com/mateo-m/empo-app/commit/6d84afa74df9de2b7ec10cfe8a07b4859e5434c9))
- Support basic and micro profile controllers (#105) ([`11dbd06`](https://github.com/mateo-m/empo-app/commit/11dbd063a7173e9fb2f05b791b257a4699635364))
- Report the frame rate the game asks for ([`f32ef17`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/f32ef177794681e9a3a5080afa01ebce7f87a801))
- Rebuild Zeus81 Bitmap Export on native pixel access ([`a635062`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/a6350624f0911672033d8563657ac107f6e884cc))
- Record swallowed exceptions and dump them as RAISETRACE ([`026d722`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/026d722b0fd6e7771037e469099a53e59a195fdc))
- Native EVP crypto with an OpenSSL facade for era Ruby VMs ([`6eca98c`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/6eca98cf78956f44cba9fed783fe1d7b890e8f17))
- Close the network parity gaps across all Ruby VMs ([`852031a`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/852031a19e15498fe4ebbb171c05fedeca19839c))
- Back the wininet downloader API with HTTPLite ([`e0e0be6`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/e0e0be670aba7f6bf9391a7f85e3c5ba1dfc4317))

### Other

- Extract pure import/migration logic and cover it ([`a5020f9`](https://github.com/mateo-m/empo-app/commit/a5020f9cec8822c5c9c6eeb3577fac7a2471846f))
- Extract d-pad touch logic to GameProbe and cover it ([`5e5947e`](https://github.com/mateo-m/empo-app/commit/5e5947e7a4bd8b4096de98ba8d9346247a0f202f))
- Close mutation gaps ([`eb7b9d1`](https://github.com/mateo-m/empo-app/commit/eb7b9d1fc423282f444a37695ff4714e39610beb))
- Derive from a hand-authored landscape source ([`c8135ce`](https://github.com/mateo-m/empo-app/commit/c8135ce6a25f527be223a743301c71fbe7bef303))
- Keep the landscape fixture inside the touch zone ([`9baf7f3`](https://github.com/mateo-m/empo-app/commit/9baf7f3ac1b477f210b9ee099b8957cbedd2c347))

### Performance

- Granular card invalidation and off-main artwork decodes (#106) ([`f323d02`](https://github.com/mateo-m/empo-app/commit/f323d0236744bd2466383c91c05564ec4ca8b821))
- Pin RGSS thread to user-interactive QoS ([`0575d43`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/0575d4320eb4fc131ad31979c3e1c81a335138b0))

### Refactor

- Rename shared data directory SaveData to GameData ([`fb4527f`](https://github.com/mateo-m/empo-app/commit/fb4527f68025789f23674880640a400956051835))

## 0.4.2 - 2026-07-23

### Bug Fixes

- Restore https support via single-source buildconfig header ([`2645e14`](https://github.com/mateo-m/empo-app/commit/2645e14d3b8834608c1541ba8eafd1500129fa7e))

### Chores

- Pin native-2026-07-23 native prebuilts ([`043bb12`](https://github.com/mateo-m/empo-app/commit/043bb122c1e24b6bc04ed96a3de09cebe20c4ef9))

### Documentation

- Reorganize documentation ([`9f49ce0`](https://github.com/mateo-m/empo-app/commit/9f49ce01e07516ee27ba14939e7e5d0e747c72b1))

### Features

- Parse config files with the engine's json5pp parser ([`42806c4`](https://github.com/mateo-m/empo-app/commit/42806c47d09884091b8133f8fb7f5a7aefdb7a02))

### Other

- Assert manifest round trip at the wire level ([`b5a2607`](https://github.com/mateo-m/empo-app/commit/b5a26078b6d3ece7a25a3db95b8cbcb956bb3602))
- Compare json5pp-parsed coordinates with a tolerance ([`efd896b`](https://github.com/mateo-m/empo-app/commit/efd896bc0dbdd279686e9bc9a695b01bfcab2640))

### Refactor

- Remove the curated patch distribution ([`d0dd896`](https://github.com/mateo-m/empo-app/commit/d0dd896be8f7b257be016c73b3561a38b884a296))

### UI

- Cleanup comments & docs ([`b9960a7`](https://github.com/mateo-m/empo-app/commit/b9960a7e23f300314aa57e8427d4a59f5dfcb02c))

## 0.4.1 - 2026-07-22

### Bug Fixes

- Grant release workflow pull-requests write for the sync PR ([`62c2d10`](https://github.com/mateo-m/empo-app/commit/62c2d106a4c19d42af553baf6592503754ba0649))
- Format generated altstore-source.json before the sync commit ([`f99e31f`](https://github.com/mateo-m/empo-app/commit/f99e31fe55e4f4ef1ecbf0c5bb18dd39d977ad2d))
- Newline-terminate the announce notes heredoc ([`3d88bc5`](https://github.com/mateo-m/empo-app/commit/3d88bc528e95dda1af332b067e889b7d0fe328f6))
- Coerce truthy values in strict bool property setters ([`1ecec48`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/1ecec48cabbd40dfdfc8162d1a6248fcbe4ca9d7))

### CI

- Consolidate nine workflows into ci, release, and deps-publish ([`0a36f70`](https://github.com/mateo-m/empo-app/commit/0a36f70a4ff0d4e8a5acba7dad55b336b8471d65))
- Announce mode to re-post a release to Discord ([`a11629d`](https://github.com/mateo-m/empo-app/commit/a11629d823e9e2d98b596be07a67d9b693ff60e8))

### Chores

- Bump submodule with bool-coercion postload for strict setters ([`4b8f1a4`](https://github.com/mateo-m/empo-app/commit/4b8f1a45e6f88c8503137d136fd77abc7d261e6d))
- Pin native-2026-07-22-r4 with bool-coercion binding objects ([`5428219`](https://github.com/mateo-m/empo-app/commit/5428219c0a1ee48afabcdbc0300b5a3ba15ffb2c))

### Release

- Finish releases from release.sh without a sync PR ([`a133ae6`](https://github.com/mateo-m/empo-app/commit/a133ae6c628f14466e8968e1027c477d8bb6984c))

## 0.4.0 - 2026-07-22

### Bug Fixes

- Skip engine-core check during native hydration ([`e574c88`](https://github.com/mateo-m/empo-app/commit/e574c88dd7ad5afe306db0cfd6cd6e95d4147187))
- Shim versioned automake names and disable matrix fail-fast ([`bb1eddc`](https://github.com/mateo-m/empo-app/commit/bb1eddcecb1ad64d3ba5e527bfdfe154393df57f))
- Scope submodule url rewrite per-command for self-hosted safety ([`08a08c1`](https://github.com/mateo-m/empo-app/commit/08a08c11897039fef61324fb43eac4cae3870864))
- Normalize autotools mtimes instead of shimming automake versions ([`136cf87`](https://github.com/mateo-m/empo-app/commit/136cf8724923f03e382e006379d67ef9b35cdd9b))
- Never run automake refresh rules in the sdl2_ttf build ([`35cea66`](https://github.com/mateo-m/empo-app/commit/35cea66765f9e6e12b43de3b4cc4018def9a73b2))
- Preserve hand-added overlay keys on settings writes ([`c7356a2`](https://github.com/mateo-m/empo-app/commit/c7356a2f38f2853ef17a736d6467fec33b9988e5))
- Normalize removed TRUE constant in old-ruby mkconfig for modern host rubies ([`3b4105c`](https://github.com/mateo-m/empo-app/commit/3b4105cdb9cda330a1673bde9fecc7a1de39ed75))
- API-signed PR flow for bot commits and pin CI-built native-2026-07-20-r3 ([`c42d2c5`](https://github.com/mateo-m/empo-app/commit/c42d2c5548d3dc81a2bcc446e90d27296c037f12))
- Gate defScreen null patches on the base defining them ([`5aacd06`](https://github.com/mateo-m/empo-app/commit/5aacd0663464a02d5f40248e0aff3b10a5d4bb8c))
- Pin system ruby as host ruby for ruby18/19 trees ([`a740447`](https://github.com/mateo-m/empo-app/commit/a740447e5c7f1717a3d14ecab15e9f0462c5a4e9))
- Point-space translation geometry with no-overlap guarantee ([`436125f`](https://github.com/mateo-m/empo-app/commit/436125f5f626e4673aa518be9fd866646e12c15f))
- Re-translate on game rect change, d-pad obstacle, portrait band ([`4336a4b`](https://github.com/mateo-m/empo-app/commit/4336a4bdaea9b443d966a2959fb8f8db32e07d4d))
- Return seconds from Graphics.delta for Essentials v21 games ([`874635d`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/874635ddd56c8e813f536fab1d2dd7b50656e746))
- Tag Ruby 1.9 script strings UTF-8 instead of ASCII-8BIT ([`36db844`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/36db844b68c414ff6c96099640855196e6d188aa))
- Surface audio open/decode failures in the debug log ([`125fda4`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/125fda4648f50d6453087ba776e6e9691a10d697))
- Casefold FileTest checks and File.open retry on case-sensitive FS ([`568b6c8`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/568b6c8f422b41affd9d3982a0363d7ea3d791d9))
- Publish mouse screenOffset in top-left window points ([`562715f`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/562715ffbd5823219338d252f7ebe7ceda4a256f))

### CI

- Add simulator build gate for PRs and main ([`a80a6b2`](https://github.com/mateo-m/empo-app/commit/a80a6b2237b90c40e172c527d2c8ef27aa06919d))
- Build, audit, publish, and re-pin releases from CI ([`d0b7e28`](https://github.com/mateo-m/empo-app/commit/d0b7e283708daf217f8b81ae3c881c71b0f84350))
- Add on-demand native deps publish workflow ([`dd44e66`](https://github.com/mateo-m/empo-app/commit/dd44e667c8e89027ebd41a267fe7e51866de6485))
- Clone submodules over https on runners ([`46a6387`](https://github.com/mateo-m/empo-app/commit/46a6387d1410c52fbc699b78b3341ec70d29b724))
- Create empty Signing.xcconfig before xcodegen ([`9ca5be8`](https://github.com/mateo-m/empo-app/commit/9ca5be835c881a8cecec6480e99fa0908155e952))
- Allow manual dispatch of lint and format workflows ([`5310d9c`](https://github.com/mateo-m/empo-app/commit/5310d9c34b0aadfe51c4a26cd20c506d35906544))
- Create pin and release-sync PRs with EMPO_APP_BOT_TOKEN when present ([`b824af1`](https://github.com/mateo-m/empo-app/commit/b824af1ded7d7ac421179d0438eade5ea3b2c221))
- Dispatch required checks on bot-created PR branches via actions PAT ([`0d92a4f`](https://github.com/mateo-m/empo-app/commit/0d92a4f9c864b12c8b7807a177ed93a2a93091ea))
- Dispatch required checks on bot-created PR branches ([`9d999af`](https://github.com/mateo-m/empo-app/commit/9d999af63d126a58aa5132f28a665d2facdf7b1a))
- Add Lint/Format summary jobs matching required check contexts ([`518454c`](https://github.com/mateo-m/empo-app/commit/518454c7e13df229f472f7c0ab98183efe48adb2))

### Chores

- Pin published engine-2026-07-20 core prebuilt ([`ee382ed`](https://github.com/mateo-m/empo-app/commit/ee382ed8d8ad1ea51ff7ba4f15fea0e52cdab6a1))
- Exclude engine prebuilt fetch stamp ([`a407205`](https://github.com/mateo-m/empo-app/commit/a4072054a35943c8865f3740899948f2d6215767))
- Bump submodule for ccache-aware core recipe ([`39f7d6f`](https://github.com/mateo-m/empo-app/commit/39f7d6fccca74e556129f6fa49bd0b0af0bbd3df))
- Pin native-2026-07-20-r2 with rebuilt merged objects ([`9c8314d`](https://github.com/mateo-m/empo-app/commit/9c8314d425d800c717934be99cea52fa7142c59e))
- Pin engine-2026-07-21 with config overlay bridge ([`02546a1`](https://github.com/mateo-m/empo-app/commit/02546a118db3536cc1b903f87a1a45c20e095eb1))
- Pin native-2026-07-20-r4 native prebuilts (#86) ([`44c7b59`](https://github.com/mateo-m/empo-app/commit/44c7b598b22910e84b103c24907371b8a8f61a0c))
- Pin native-2026-07-21 native prebuilts (#88) ([`0e969c4`](https://github.com/mateo-m/empo-app/commit/0e969c439efa4eb7cf17142e94a5a633432d5620))
- Commit schema generator cap change (16 to 21) ([`9908c96`](https://github.com/mateo-m/empo-app/commit/9908c96fb6d0612a8dd49b31f27f26b790c149fe))
- Pin engine-2026-07-22 with casefold file checks and audio logging ([`74c6952`](https://github.com/mateo-m/empo-app/commit/74c695246af0cda92af65a3bb286b12e4c6ae8d4))
- Pin native-2026-07-22 with rebuilt casefold binding objects ([`72179bf`](https://github.com/mateo-m/empo-app/commit/72179bf8d073e1007c1860e1919e191957a19084))
- Pin native-2026-07-22-r2 with UTF-8 script-string binding objects ([`85fda50`](https://github.com/mateo-m/empo-app/commit/85fda507764e607b1c70b7e4e3e0559e106bf273))
- Bump submodule with Graphics.delta seconds shim for Essentials v21 ([`434eda1`](https://github.com/mateo-m/empo-app/commit/434eda1a94112b5aa2c677c2acca53b883951c19))
- Pin native-2026-07-22-r3 with Graphics.delta compat postload binding objects ([`7c43e05`](https://github.com/mateo-m/empo-app/commit/7c43e0580336de16f6c24e1a066f45e836b9e10d))

### Features

- Route dispatch workflows to the self-hosted Mac runner on request ([`c437511`](https://github.com/mateo-m/empo-app/commit/c4375112d624557e360f31bd0a4c540c935a8bdd))
- Persist player controls as shareable EmpoState/controls.json manifest ([`f2e24f0`](https://github.com/mateo-m/empo-app/commit/f2e24f092b358b32d9a627abc21dbbb3c6d4ab64))
- Make game settings an accessor over EmpoState/mkxp.json ([`b94773b`](https://github.com/mateo-m/empo-app/commit/b94773b993ecfd41db4780d665872525871579e2))
- Sparse mkxp overlay with composed engine config ([`b67986f`](https://github.com/mateo-m/empo-app/commit/b67986f55edd17e847bff36cd958fdce90be8836))
- In-memory mkxp config overlay bridge ([`104155c`](https://github.com/mateo-m/empo-app/commit/104155c7f8e6d803bee762ccd20e0b3d49b39229))
- Translate Kirin kirin-touch-controls.json touch layouts ([`5006847`](https://github.com/mateo-m/empo-app/commit/5006847951051801ed158b4fcc51b03fa502be9f))
- Translate JoiPlay gamepad.json layouts at load time ([`e150b99`](https://github.com/mateo-m/empo-app/commit/e150b99034fb029fdc86c00700a44c72ae739c0e))
- Touch screen mouse emulation with per-game toggle ([`6995cc4`](https://github.com/mateo-m/empo-app/commit/6995cc43ffc77a60ed5fc64547d0ad71f507a69b))
- Kirin dpad in left grid with orientation-invariant arrangement ([`91a726c`](https://github.com/mateo-m/empo-app/commit/91a726c1843a3f7511f622d50197a21c50180cb0))
- Derive missing orientation from single-orientation layouts ([`10ca9ad`](https://github.com/mateo-m/empo-app/commit/10ca9ad1bb750a8d3b203fe59a8049dcc60f7783))
- Derive missing orientation from single-orientation layouts ([`106efc0`](https://github.com/mateo-m/empo-app/commit/106efc02fe85f38a1e24b68da3bd83bfc2e4bfd3))
- Opt-in touch-synthesized mouse input via bridge flag ([`8674ba5`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/8674ba5d42355d9448f0f5d6260fbbf9250b3b36))
- In-memory config overlay JSON API ([`2328000`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/2328000b19bb2c06bb30380cf5712ab1aefa5a43))
- Degrade app_bridge API to inline no-op stubs off mobile ([`07b8122`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/07b812277d5e6f04bf62aa736f70e4bc6f3821d1))
- Move iOS system and filesystem impls into the engine tree ([`33b4cc3`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/33b4cc31c7dcc97831d337db5b3c1edabc9057ec))

### Performance

- Build deps trees on parallel runners and hydrate ANGLE first ([`05b3ab0`](https://github.com/mateo-m/empo-app/commit/05b3ab0f02340ffb5ead1308054e035106c2941e))

### Refactor

- Link engine core as prebuilt libmkxpz-core.a from the submodule recipe ([`3b5d246`](https://github.com/mateo-m/empo-app/commit/3b5d246c79b6f0a0ef5e5c08e478dc0956532986))

### Release

- Tag pinned engine commit empo-v<version> per release ([`49f8afc`](https://github.com/mateo-m/empo-app/commit/49f8afc088b4407e36c2a5c6c38a416b090136d3))

## 0.3.0 - 2026-07-20

### Bug Fixes

- Reject JSON booleans in controls manifest numeric fields ([`aee5159`](https://github.com/mateo-m/empo-app/commit/aee515913dc864a896c14687064719d75bc40922))
- Animate reset to resolved touch layout ([`e13bb8d`](https://github.com/mateo-m/empo-app/commit/e13bb8d40c62544066d278f32643905091c7fada))
- Refcount held scancodes so shared-key elements release correctly ([`360585b`](https://github.com/mateo-m/empo-app/commit/360585b34a6ec3806553d7de3ba9c6519b59882c))
- Remap picker group fixes and release held keys on listen-mode suppression ([`52ad07b`](https://github.com/mateo-m/empo-app/commit/52ad07be16ac8662165101faaafee15363e6c752))
- Invalidate pending stagger-add tasks when undo replaces the layout ([`34ce11b`](https://github.com/mateo-m/empo-app/commit/34ce11b13a1e0696f0183a96c2288c739124ea07))
- Make JSON boolean detection portable to Linux ([`9253120`](https://github.com/mateo-m/empo-app/commit/9253120504cc63e369eac065de854392dee910c6))
- Detect JSON booleans via objCType for cross-platform correctness ([`0ae909b`](https://github.com/mateo-m/empo-app/commit/0ae909b991e1576033d82d0eea98a9aeb82c61b3))
- Match engine JSON5 tolerance when projecting mkxp.json ([`79dd0bb`](https://github.com/mateo-m/empo-app/commit/79dd0bbece67fba9d6b674d8e2a1782ffb75a22c))
- Restore upstream patches key, move script patcher to scriptPatches ([`f789a3f`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/f789a3ff9a1c8d45e996d3e8155a0a20bc432d62))

### Chores

- Bump mkxp-z-apple-mobile for upstream patches key rollback ([`35f0396`](https://github.com/mateo-m/empo-app/commit/35f0396792191ca35be48d085a81793fc8e6c673))
- Pin native-2026-07-20 ([`77e1eac`](https://github.com/mateo-m/empo-app/commit/77e1eac8bf07a09b5e6029c5b9a1b14ab85b6710))

### Documentation

- Publish JSON Schema and example manifest ([`bfbbbd3`](https://github.com/mateo-m/empo-app/commit/bfbbbd38073c6fb0854dd87e2460aaaa7fa96fc3))
- Developer guide for the controls manifest format ([`6026e5d`](https://github.com/mateo-m/empo-app/commit/6026e5d26fda02f4f166a13c394165e1c683b02e))
- Action-first restructure of the controls guide ([`5b3df9c`](https://github.com/mateo-m/empo-app/commit/5b3df9c858af782d0ca8e9f0385ea343f681599f))
- State the 128 KiB cap as validator rule V001 ([`1998144`](https://github.com/mateo-m/empo-app/commit/199814412d454adb43251afe2332f09cb44dbeb7))
- Drop unexplained error-code jargon from the file-format section ([`6149d31`](https://github.com/mateo-m/empo-app/commit/6149d31181f147528858891a6297e512cb6272b3))
- Root controls.json as the standard manifest location ([`cc83eb5`](https://github.com/mateo-m/empo-app/commit/cc83eb5472a7bb324bff20e09fda3354b84f0c39))

### Features

- Add controls manifest parser and key table ([`2e4e50a`](https://github.com/mateo-m/empo-app/commit/2e4e50af43532aa59d5e51089600f9c95fc8a41b))
- Wire dev touch layouts from controls.json ([`17b58fa`](https://github.com/mateo-m/empo-app/commit/17b58fa8c2942776187bd68c58026b52c80be6b3))
- Host-side controller input layer with builtin keyboard map ([`9da8296`](https://github.com/mateo-m/empo-app/commit/9da8296eb86a48c9aef1fb0df77100fd7e26a88b))
- Four-layer controller map resolution and user overrides ([`a54302d`](https://github.com/mateo-m/empo-app/commit/a54302d6927319171e3aeb1d9ebed3f4dcf22e7b))
- Controller remap UI with per-game and global scopes ([`ac775cb`](https://github.com/mateo-m/empo-app/commit/ac775cb0ba74c7d43cdddad9e1f88fb8945b582e))
- Undo layout edits in controls edit mode ([`d1d3973`](https://github.com/mateo-m/empo-app/commit/d1d39733c59580597a910223c3d8f141a29a0dbf))
- Accept root-level controls.json as second manifest location ([`01f9bfe`](https://github.com/mateo-m/empo-app/commit/01f9bfe4c046e3b98a637e5c1c2579b12384fbab))
- Add game-controller capture toggle for host input layers ([`92cee3e`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/92cee3ed21804e89c960fd43636524349af19c3f))

### Refactor

- Drop the purposeless name field from the manifest format ([`2ec5fe0`](https://github.com/mateo-m/empo-app/commit/2ec5fe01b2420c75d7b1f95c88db81523f2f4852))

## 0.2.13 - 2026-07-19

### Bug Fixes

- Keyboard no longer resizes the embedded game view ([`8fe929f`](https://github.com/mateo-m/empo-app/commit/8fe929f33e2996c897d018b9a60426b3d1decf3f))
- Inset and center keyboard accessory rows within the horizontal safe area ([`075367c`](https://github.com/mateo-m/empo-app/commit/075367c83d52de72378da963df3e87b88105ab47))
- Apply_overrides preserves input string encoding instead of returning ASCII-8BIT ([`f0b4f84`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/f0b4f84cb5ed6b1e138b2b7e4cf2149fc0b803a2))
- OpenRead falls back to live single-dir enumeration on stale path-cache miss ([`2863b92`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/2863b925ceb54c72badd56512f514714b3dde121))

### Chores

- Pin native-2026-07-18 ([`b6c9e1e`](https://github.com/mateo-m/empo-app/commit/b6c9e1e8becb2c270005e8eb38505b205b26926e))
- Pin native-2026-07-18-r2 ([`975ec13`](https://github.com/mateo-m/empo-app/commit/975ec130ce7a8748e91b73f344f41a99257d871e))
- Bump mkxp-z-apple-mobile (rubocop cache ignore) ([`def3661`](https://github.com/mateo-m/empo-app/commit/def3661c900ff46cfc6a8be86cb875ec2e9a3eff))
- Bump mkxp-z-apple-mobile (stale path-cache fallback for runtime-written files) ([`55f8484`](https://github.com/mateo-m/empo-app/commit/55f84847becb0f9aa697fa5a495d038196e0b902))
- Bump mkxp-z-apple-mobile (apply_overrides UTF-8 encoding fix) ([`7d8029c`](https://github.com/mateo-m/empo-app/commit/7d8029c6207426779d9290243f5bebaf48de5802))
- Pin native-2026-07-19 ([`fbae312`](https://github.com/mateo-m/empo-app/commit/fbae31262a1b175c8051563cf7dc52a9574c5893))

### Features

- Socket exts for all three Rubies + bundled pure-Ruby stdlib trees ([`a341e8f`](https://github.com/mateo-m/empo-app/commit/a341e8f054547f7ac03bb1921ad8f138faff02cf))
- Per-game network access toggle, CA bundle wiring, Ruby stdlib bundling ([`c633997`](https://github.com/mateo-m/empo-app/commit/c633997352b54d5d52cc5700d8fa4c731ca8309e))
- Upgrade OpenSSL 1.1.1w -> 3.5.7 LTS ([`8325d49`](https://github.com/mateo-m/empo-app/commit/8325d4977e354ff362797dc8a4193dfe1758695f))
- Silent weekly CA bundle auto-refresh + airplane-mode toggle copy ([`f5f18d3`](https://github.com/mateo-m/empo-app/commit/f5f18d32deedaf02e45ccef15e20ecf7097ca6f7))
- Quick first-pass scan so the splash lifts on a settled library ([`34acf7b`](https://github.com/mateo-m/empo-app/commit/34acf7b773a03d5e703077670e1be6921fad298b))
- Network-off now simulates airplane mode instead of missing libraries ([`35bc11b`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/35bc11ba39173a5de9059946a184a376fe0d918e))
- Real TLS networking, streaming HTTPLite.download, Net::HTTP facade, host network toggle ([`19e2d47`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/19e2d471e6651e2e8a65d2c81eb496dcbd13bc71))

### Release

- Link AltStore and Sideloadly in notes ([`abb097f`](https://github.com/mateo-m/empo-app/commit/abb097f8ed7dc3ea341f4ecd5a67df02d1ed61fc))

## 0.2.12 - 2026-07-17

### Bug Fixes

- Migrate misjoined UserData saves and pin slash fix ([`4604767`](https://github.com/mateo-m/empo-app/commit/4604767f507275eb3c4aefe584bb331461152374))
- Keep trailing slash on System.data_directory for PE saves ([`8d38dfd`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/8d38dfd5e48dfc3cee43b84aa12649f758f7d591))

### Chores

- Pin native-2026-07-17 with data_directory slash fix ([`c8af7a8`](https://github.com/mateo-m/empo-app/commit/c8af7a88d42842ea92c5b0358aa1706738706372))

## 0.2.11 - 2026-07-16

### Bug Fixes

- Rbconfig fallback, Audio.se_play_position shim, kwargs-safe Dir/File wrappers for the desktop script path ([`37b4a50`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/37b4a50563db0a663dae4bc384ecf48053a54631))

### Chores

- Pin native-2026-07-16-r3 with JoiPlay-compat toggle engine ([`afa2a67`](https://github.com/mateo-m/empo-app/commit/afa2a67e461d1792ced8d59c09201837130dc061))

### Features

- Per-game JoiPlay compatibility toggle in Game Settings, default off ([`7691ebf`](https://github.com/mateo-m/empo-app/commit/7691ebf9bcf3faca0de2898f58394df1dc2374de))
- Let the host toggle the JoiPlay-compat $joiplay signal per boot, default off ([`dd4b2b1`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/dd4b2b1c0813c41b716b5f60d5c9852c33e33228))

## 0.2.10 - 2026-07-16

### Bug Fixes

- Cover Dir.each_child in save-path remap ([`c45ad1a`](https://github.com/mateo-m/empo-app/commit/c45ad1a54cc7df52ebe6c75a6ca38f62f40ecd80))
- Survive game-requested exit instead of aborting on shutdown ([`a637bc4`](https://github.com/mateo-m/empo-app/commit/a637bc446cc919dd8afb29e195d42b65a3cbc194))
- Treat SystemExit as clean exit and surface the game's parting print ([`d4b1819`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/d4b181926950b9d0cf0800974d259074d68c58f0))
- Tear down ANGLE on host shutdown, not SDL_GL_DeleteContext ([`6ae39de`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/6ae39de338ba18a4f930d60725fc33fca10893d7))
- Remap Dir.each_child and children into the save dir ([`e68567c`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/e68567c002f66ed0a0f04a86c7ff3e850f618c6c))

### Chores

- Pin native-2026-07-16 and require binding fingerprint stamp ([`c146710`](https://github.com/mateo-m/empo-app/commit/c1467103f0033902f1ab5270cf2b70912c612316))
- Pin native-2026-07-16-r2 with clean-exit engine fixes ([`99f6c38`](https://github.com/mateo-m/empo-app/commit/99f6c38dff85b4134931b981306641745630bc4a))

### Features

- Identify as "empo" to game scripts via launcher identity ([`534d83e`](https://github.com/mateo-m/empo-app/commit/534d83e5102c31ba109d90a1e6d6b0d80853eb6c))
- Stamp engine binding fingerprint in debug log header ([`e7bb580`](https://github.com/mateo-m/empo-app/commit/e7bb580d06c994b2c3995d3130ac3877a2f12f63))
- Import self-extracting .exe installers via vendored libmspack ([`ba6d766`](https://github.com/mateo-m/empo-app/commit/ba6d766ab98f2c8e1dbcff2da59f0aa721918b74))
- Let the host declare a launcher identity for game scripts ([`b24a641`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/b24a64161359db5a1c256bb261dc39bb62f6d8d0))

## 0.2.9 - 2026-07-08

### Bug Fixes

- Allow continuing past RTP launch warning ([`5c941a4`](https://github.com/mateo-m/empo-app/commit/5c941a45dd2a1f15f2bfa5f46b1be0633236517e))

## 0.2.8 - 2026-07-08

### Bug Fixes

- Embed SDL view and restore play controls ([`7303900`](https://github.com/mateo-m/empo-app/commit/7303900642903f01b5793575e599c9a47ab5df89))

### Features

- Expose SDL UIKit window for host embedding ([`7be137e`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/7be137e83301c701bc60b3eb39c7fcec70fbf8d4))

## 0.2.7 - 2026-07-08

### Bug Fixes

- Avoid SIGPIPE in audit-ipa GitInfo grep ([`c92c9c5`](https://github.com/mateo-m/empo-app/commit/c92c9c55fe80bd0b5d3ac967b1acfba5d7535c90))
- Adopt UIScene lifecycle for iOS 27 SDK ([`41d93fd`](https://github.com/mateo-m/empo-app/commit/41d93fdf577049877e22a0dd5bcc0734489011e6))
- Restore game rendering and Insurgence cheats after UIScene migration ([`964a9d3`](https://github.com/mateo-m/empo-app/commit/964a9d3ad06d5c1bee7b2be205b31df71ed02229))
- Apply SDL iOS fixes via build-time patches ([`d50670b`](https://github.com/mateo-m/empo-app/commit/d50670bfdd7171892fcc93ecb266dfc1b79997b9))
- Info-alert UX for game msgbox and guard stale mkxp merges ([`5aeacc9`](https://github.com/mateo-m/empo-app/commit/5aeacc96c6cb91e1c7085bbe60ad86c0cef73649))
- Block RTP-dependent games and fix spaced Game.ini keys ([`da4b493`](https://github.com/mateo-m/empo-app/commit/da4b493a698d7f618efe5dd289b800bc9f3e86f5))
- Block RTP-dependent games and fix spaced Game.ini keys ([`d877c75`](https://github.com/mateo-m/empo-app/commit/d877c7517cc3eb369d3493a0b0c560c594694e16))
- Gate graphics compat prepend for Ruby 1.9 ([`ebada7c`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/ebada7cc377d23d9664c01ba10d2683be209b252))
- Harden save-path remap for Save-dir games ([`6e9198e`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/6e9198ecf15507e45488e0a019668eb4c225d22d))
- Surface PE print exceptions and guard TrainerType id_number on v21 ([`8eb73db`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/8eb73db61d84627f9bf461665ebe6237216b55b5))
- Bind msgbox on RGSS1 and route game dialogs via info channel ([`2afaa63`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/2afaa631ee2e5490b270f1a8a82e4dbb7adbc584))
- Guard PE in_menu setter for older forks ([`fb4e90f`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/fb4e90fa7e59ba4ac857cff55c238006027eef06))

### Chores

- Run mkxp-z rubocop in pre-push (#75) ([`8c224fa`](https://github.com/mateo-m/empo-app/commit/8c224fa3755f37fcc66dbf90746b9e8b7c5cf529))
- Gitignore Empo derived data directory ([`c57a9ae`](https://github.com/mateo-m/empo-app/commit/c57a9ae269b481cf2fea90ae8190d784d6224f7c))
- Bump mkxp-z submodule ([`aca579e`](https://github.com/mateo-m/empo-app/commit/aca579e2ff1048a0a3ba81f60c9da6e35a5381b2))
- Bump mkxp-z submodule ([`8dcae40`](https://github.com/mateo-m/empo-app/commit/8dcae406a2369df130007ff9d85dae522d45c0bc))
- Bump mkxp-z submodule ([`d82f2f5`](https://github.com/mateo-m/empo-app/commit/d82f2f530c1bf2f762a004f5d943e5f0f809ec4e))
- Bump mkxp-z submodule ([`99379f8`](https://github.com/mateo-m/empo-app/commit/99379f8809d5d4ba851611c7c77f0c1c50064c80))
- Publish shared git hooks and align submodule setup ([`8555a0f`](https://github.com/mateo-m/empo-app/commit/8555a0f8e4de5f7c7e3fe87e5d8b7ad749d2a037))
- Keep commit-message and co-author policy local-only ([`b408925`](https://github.com/mateo-m/empo-app/commit/b408925b1e4ef2a89ca18c08207bbcb1c99712ba))
- Drop local override mention from gitignore ([`4b62bd3`](https://github.com/mateo-m/empo-app/commit/4b62bd3a54442a49abd8b71993d9ef9b67891f01))

### Performance

- Overhaul game import pipeline for speed and correctness ([`2672bd6`](https://github.com/mateo-m/empo-app/commit/2672bd6fcc2f178d167962f9aaefd334cfc75495))

### Refactor

- Wire GameProbe package into Host (#76) ([`02fc08e`](https://github.com/mateo-m/empo-app/commit/02fc08e211950a3994ee45f3f10495084a49fcad))
- Extract EngineSessionCoordinator from AppState (#83) ([`86f3cda`](https://github.com/mateo-m/empo-app/commit/86f3cda0b9dd5959485367b1c9dd3c3f1fae7f44))
- Merge import orchestration into ImportPipeline (#78) ([`21b88ba`](https://github.com/mateo-m/empo-app/commit/21b88ba4935cc343c600658c70658367ebbd8c6f))
- Finish library, config projector, and input routing stack (#85) ([`eb538bc`](https://github.com/mateo-m/empo-app/commit/eb538bc952c0b8b7dd1cc73d5c3fede9ad04650f))

## 0.2.6 - 2026-06-22

### Bug Fixes

- Point 0.2.2–0.2.4 downloads at reissued release tags ([`b84e79c`](https://github.com/mateo-m/empo-app/commit/b84e79c367d2e577ee73072dd6065a6035b18c48))
- Fix `totalPlayTime` and `lastPlayed` values not being modified ([`1598bd5`](https://github.com/mateo-m/empo-app/commit/1598bd5af0a26f19a9f90455994c3284f95bb140))
- Fix Bun types ([`dd9c264`](https://github.com/mateo-m/empo-app/commit/dd9c264476daaf026d35521c735055334b6b565f))
- Fix type errors ([`de61b34`](https://github.com/mateo-m/empo-app/commit/de61b34694efd7c0ce46950e590db4a450663c25))
- Repair has_platform under pipefail ([`dde2777`](https://github.com/mateo-m/empo-app/commit/dde2777846dbbcd189d2eaa5eb69dbc67d78159c))
- Collapse relative paths in normalize on ios ([`1b9f918`](https://github.com/mateo-m/empo-app/commit/1b9f918ec95af2cae2a30fbb809d81d0f27773f9))
- Ignore desktop.ini in RPG Maker import preflight ([`f2e6cde`](https://github.com/mateo-m/empo-app/commit/f2e6cde87d7c8346c6d004463059b919aa853493))
- Unblock engine error dialog and guard Foundation paths ([`52982ff`](https://github.com/mateo-m/empo-app/commit/52982ff669e74563690a13fdf96207f85b1ec2d3))
- Restore Ruby 1.8 prelude in native dep builds ([`7486578`](https://github.com/mateo-m/empo-app/commit/74865780b752e00dff851df87c3181480c16a7b9))
- Wire script-bootstrap eval receiver for multiruby builds ([`0cbdb24`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/0cbdb246a7397e7234b3a01961573a573dc0e5ca))
- Wait for error dismiss before RGSS teardown on ios ([`7a8a3f9`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/7a8a3f96fb66aae8c94ffbd1de805431a254ec74))
- Collapse relative paths to "." in normalize ([`75f48b4`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/75f48b467969f360a4044bc1ac02c599ba0244dd))
- Order session config types after Ruby enums ([`570ba03`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/570ba03ff2fb48e349f4bed05b9a40ad3b8b14c1))
- Define MKXPVerticalAlignment before MKXPSessionConfig ([`7732108`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/7732108b69521597f1f246d32583f4e66bdbdacc))
- Define MKXPVerticalAlignment before MKXPSessionConfig ([`523cb72`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/523cb72595b5ebb0feb4978f5fd878e3c4ff9865))

### Chores

- Update Discord invite link ([`ac1115d`](https://github.com/mateo-m/empo-app/commit/ac1115df22676eb43bfcb36da5d6e07f11aaec76))
- Cleanup releases ([`975f92a`](https://github.com/mateo-m/empo-app/commit/975f92a0762e2bdde659368cf02e30f8cdfe3ebd))
- Cleanup unused lockfile ([`eac0190`](https://github.com/mateo-m/empo-app/commit/eac0190605d4e553af3e4bef9ac5d894274b9526))
- Pin native deps to native-2026-06-22 ([`d9fede8`](https://github.com/mateo-m/empo-app/commit/d9fede881c4057e5407f6918fd502dbbedda36cf))

### Refactor

- Architecture overhaul (#74) ([`7812669`](https://github.com/mateo-m/empo-app/commit/7812669467e133e116e1f529aaedf9eef2854f5e))

## 0.2.5 - 2026-06-09

### Bug Fixes

- Register GitInfo in xcodegen and update mkxp for Ruby 1.8 boot ([`cac317b`](https://github.com/mateo-m/empo-app/commit/cac317b609083774b527988ead1c83a6f1dec52e))
- Skip Dir.exist? alias on Ruby 1.8 ([`545a45a`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/545a45a3ddf10cfab2f01e8302c450be4f14d0a3))

## 0.2.4 - 2026-06-09

### Bug Fixes

- Harden device deps pipeline and error alert handling ([`40d1a4c`](https://github.com/mateo-m/empo-app/commit/40d1a4c1299f51d807481520364e0e34dc728229))
- Patch Ruby 1.8 cross-compile fake template ([`ab208a3`](https://github.com/mateo-m/empo-app/commit/ab208a38f24cdfb33917696e75675282a3ba8814))
- Fix Ruby 1.8 cross-compile on modern macOS hosts ([`c6f7bbc`](https://github.com/mateo-m/empo-app/commit/c6f7bbc8e24a1d04e741c7ebda3f70820e6cb3ab))
- Point Ruby 3.1 openssl ext at device OpenSSL ([`54b0fca`](https://github.com/mateo-m/empo-app/commit/54b0fcae3dab078e9b420abf11f1d1d6d8374c9b))
- Surface EventScriptError text and keep alerts tappable ([`596c507`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/596c507f92a0c98c3d5f6d1679a389e49e5f3c86))

## 0.2.3 - 2026-06-08

### Bug Fixes

- Cache compatibility auto-detect and re-sniff on reset ([`0bcb3f5`](https://github.com/mateo-m/empo-app/commit/0bcb3f56bc8075611c37796cf91e5d95e3b02e27))
- Clean up failed imports and improve import UX ([`90e8622`](https://github.com/mateo-m/empo-app/commit/90e8622d2d90885e64b8007ee35312b7d191b12e))
- Improve update banner dismiss and interactions ([`c2fa359`](https://github.com/mateo-m/empo-app/commit/c2fa359d5c3df7017bbab2934bf298cde8ac7244))

## 0.2.2 - 2026-06-08

### Bug Fixes

- Update mkxp for exact-path bitmap resolution ([`f987a76`](https://github.com/mateo-m/empo-app/commit/f987a7678802c189d6e90caa70a3a1c922329043))
- Accept exact-path hits in Ruby casefold resolver ([`824be71`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/824be71abe4f81709fb84223395176bdd05a16c5))

### Features

- Check at launch and add manual refresh control ([`37f70ee`](https://github.com/mateo-m/empo-app/commit/37f70eed3537bafa8aca4caeaaadeb8c44dfba18))

### Release

- Sync altstore source in release script ([`0ebe322`](https://github.com/mateo-m/empo-app/commit/0ebe3222261b02e84a09b1a5d5d44b49e2665ab2))

## 0.2.1 - 2026-06-06

### Bug Fixes

- Update mkxp for Flux battle start ([`bc83a42`](https://github.com/mateo-m/empo-app/commit/bc83a425563b1f5005e7349e1c1cbb9670bfd1dc))
- Migrate user data and refresh ruby auto-detect ([`abcc86e`](https://github.com/mateo-m/empo-app/commit/abcc86e7301a2e7d3085acafc1a71d9c9ab6dbda))
- Route user data into per-game containers ([`42244ea`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/42244eac341c9f87b74be634c9d6a78d7b50df28))
- Preserve Flux bitmap keywords ([`53bd502`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/53bd5022e36f8d28e7d45970d8ccf05b6f25f602))

### Release

- Stop staging generated xcodeproj ([`8f692da`](https://github.com/mateo-m/empo-app/commit/8f692dae1f0ccb76cacdf0993320efbebb19e13e))
- Source release notes from changelog ([`721f222`](https://github.com/mateo-m/empo-app/commit/721f222ec47d00588b80ee75f4a9f6068b9db28f))
- Build ipa from clean release commit ([`57c17bb`](https://github.com/mateo-m/empo-app/commit/57c17bb816dadc6edd7e9152b0d1e3235a3805ff))

## 0.2.0 - 2026-06-05

### Bug Fixes

- Handle pokemon unicode assets and optional web probes ([`16e1679`](https://github.com/mateo-m/empo-app/commit/16e1679a079c2c89a9575efab9f18035c232776e))
- Preserve utf-8 script encodings for pokemon ([`34d3669`](https://github.com/mateo-m/empo-app/commit/34d36698e6f75e10f29af13b9fb262d1594b149a))
- Avoid Ruby 3 false-positives on legacy RGSS scripts ([`30acf38`](https://github.com/mateo-m/empo-app/commit/30acf383a52d91a4d645769d841a6f36693de676))
- Update mkxp for case-insensitive asset existence checks ([`2ff9cde`](https://github.com/mateo-m/empo-app/commit/2ff9cdee72c94bde5f519304056b6a8ef7b3eb00))
- Make Ruby file access case-insensitive on iOS ([`c0384f5`](https://github.com/mateo-m/empo-app/commit/c0384f500c275230ce335a74ceaa47a87c1640eb))
- Move casefold filesystem fallback into native bindings ([`a496d00`](https://github.com/mateo-m/empo-app/commit/a496d00c86049b8ecf929012515aef6d2ce0cfcd))
- Force archive choice paths to use monospaced text ([`2203675`](https://github.com/mateo-m/empo-app/commit/22036759e8cfab33a303df216072b326866bc02e))
- Update mkxp for pokemon runtime compatibility ([`8f17270`](https://github.com/mateo-m/empo-app/commit/8f17270dee7b80d0a37658195be1cc167aec16e5))
- Update mkxp after default-branch integration ([`4152d36`](https://github.com/mateo-m/empo-app/commit/4152d368567844e07fc70f97863a76e8da38f952))
- Repoint mkxp after branch split ([`9a8df9b`](https://github.com/mateo-m/empo-app/commit/9a8df9bd78d25e3fbb9932c8f24eb4d43494ff30))
- Remove C++17 if-initializer from app bridge ([`fe47cd3`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/fe47cd3b0c9cf7c4e6b0b4774bcc61be28b3797d))
- Move casefold filesystem fallback into native bindings ([`572ceae`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/572ceaed404cb02e09414e4f2f2be9b934d6c821))
- Make exists() use case-insensitive path fallback ([`ed2d927`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/ed2d92734d32a8c9ce3a9d801951e056b8da5cc4))
- Preserve utf-8 scripts and gate legacy binary parsing ([`c300b5e`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/c300b5e79b465a93273f35687c982c6ee2462fc2))
- Handle pokemon unicode assets and optional web probes ([`abe3ae0`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/abe3ae03d63ce1df106a060479b40a39339287d1))
- Restore pokemon compatibility on legacy runtimes (mateo-m/mkxp-z-apple-mobile#24) ([`a4ee92e`](https://github.com/mateo-m/mkxp-z-apple-mobile/commit/a4ee92eb75a70e55ddf6de0004e1be1b84e800a8))

### CI

- Opt into node 24 for js actions to silence node 20 deprecation ([`afcfba1`](https://github.com/mateo-m/empo-app/commit/afcfba167f9381067b1058abe887c38f76b7d2b9))
- Sync AltStore source from GitHub releases ([`45e9dca`](https://github.com/mateo-m/empo-app/commit/45e9dcacb480948ecc056f9396e47f69e73a7d12))
- Notify Discord on published releases ([`ff68206`](https://github.com/mateo-m/empo-app/commit/ff68206adf53204cfbe9234688e0e6304d0d308b))

### Chores

- Add discord invite link ([`5243fb2`](https://github.com/mateo-m/empo-app/commit/5243fb224a9d1790ee16d489b693292418951dc9))
- Update git ignore ([`dc3b2d2`](https://github.com/mateo-m/empo-app/commit/dc3b2d2d8ca71d3140b19438a70b6c123a586e54))
- Ignore root object files ([`fd9d312`](https://github.com/mateo-m/empo-app/commit/fd9d312a60a6f7e351c613df4d92de27af82123e))
- Adopt lefthook guardrails ([`3e3bd11`](https://github.com/mateo-m/empo-app/commit/3e3bd11b80167d41c5341c174fd90b4a3f0f5920))

### Documentation

- Document Graphics.delta timing for Vanguard ([`a310a2f`](https://github.com/mateo-m/empo-app/commit/a310a2fb637bbc0074ae149d69fdf63ac0337773))
- Add branch protection guidance ([`d156ca7`](https://github.com/mateo-m/empo-app/commit/d156ca7a44cb21840e925ffc54cda7ad96453351))
- Drop branch protection guidance ([`122c477`](https://github.com/mateo-m/empo-app/commit/122c47739d973746e855b68c08c864d441166174))

### Features

- Add pre-commit lint + format gated by file type ([`9c7efa5`](https://github.com/mateo-m/empo-app/commit/9c7efa5d3b91357b7f657114f7b3dcc6f759a5fd))
- Move archive workflow into controller ([`11a7349`](https://github.com/mateo-m/empo-app/commit/11a7349f4c68721156c153905f80c745baaa140c))
- Share update status banner across settings and library ([`f3775b3`](https://github.com/mateo-m/empo-app/commit/f3775b36e0365d76d331b4ceb5f7a7f8f50edf1a))

### Release

- Auto-update altstore-source.json with new ipa size + version ([`c95955c`](https://github.com/mateo-m/empo-app/commit/c95955c4726d14ea8bfa98f2a3b80f4173dbaa10))
- Accept major/minor/patch bump arg, derive version from latest tag ([`6046214`](https://github.com/mateo-m/empo-app/commit/604621446cfb092be806e3ecc91d1cf3e2e26543))
- Track changelog and generate release notes ([`85f3347`](https://github.com/mateo-m/empo-app/commit/85f334739966a69a3595b1609fe367bd375e59d4))

### UI

- Fix swift-format + markdownlint violations to unblock ci ([`5ab1b3d`](https://github.com/mateo-m/empo-app/commit/5ab1b3d9cc0e541231d30c8800af35df46c78c36))
- Fix yamllint warnings via inline rule disables + folded warning_cflags ([`11f542b`](https://github.com/mateo-m/empo-app/commit/11f542b522b12d31290407fa59374d4936b5b97d))

## 0.1.0 - 2026-05-07

### Bug Fixes

- Improve ruby18 cross-compilation and guard bridge queries ([`3df8bf5`](https://github.com/mateo-m/empo-app/commit/3df8bf5a474b91e361a908ca406bcf9ff6f0b817))
- Add input fix/patch for Pokemon Essentials games, patch Dir.chdir, handle post-load scripts ([`cd52c27`](https://github.com/mateo-m/empo-app/commit/cd52c27d27a7a505eb6d0cb734c31d936c67e048))
- Multi-session game compatibility for persistent ruby vm on ios ([`f580f56`](https://github.com/mateo-m/empo-app/commit/f580f56f5bc63164ac9158747f93882765fa5cd7))
- Use float cast for backingScaleFactor to avoid integer truncation ([`f17bb05`](https://github.com/mateo-m/empo-app/commit/f17bb05be92d8351d338c7dfb54728d32860c9a0))
- Correct gitignore entry for generated git info file ([`0731a86`](https://github.com/mateo-m/empo-app/commit/0731a86d33c9109cc767d83724c9a02f7b04e874))
- Prune old debug log files on launch, keep last 20 ([`8e20f5e`](https://github.com/mateo-m/empo-app/commit/8e20f5efe876b160671324a876daefbfc6433ef6))
- Hero zoom animation in list view mode ([`48fc78d`](https://github.com/mateo-m/empo-app/commit/48fc78d5e51b0fd07f8b1cc966a7dc6d04a4389e))
- IOS graphics init, resize guards, and error routing through bridge ([`48da960`](https://github.com/mateo-m/empo-app/commit/48da9601abbd5cb1ab5efd2584e84f6c50c8003e))
- Rotation crash caused by concurrent GL context access during renderbuffer resize ([`3d4f1f4`](https://github.com/mateo-m/empo-app/commit/3d4f1f4653dee6475da23f8d7edb64683bdad722))
- Grayscale animation in list view and show original title on game cards ([`1f04a47`](https://github.com/mateo-m/empo-app/commit/1f04a47c4e759e1c711a3c221eaf1fe5e262c284))
- Library header gap bug, code audit fixes, and swiftui-pro skill ([`2b09bee`](https://github.com/mateo-m/empo-app/commit/2b09beedef994aeaaa4aa5d72a4b9d47d6aecedf))
- Thread safety and code quality issues in C++ bridge layer ([`500d4fb`](https://github.com/mateo-m/empo-app/commit/500d4fbd90c92393f9ac25813ca5780afd04b7d2))
- Synchronous present to prevent SIGSEGV during rapid device rotation ([`b27cecc`](https://github.com/mateo-m/empo-app/commit/b27cecc3b636ae0736277d85141de6d154ad6fa3))
- Neutralize tint bleed on alerts and make Delete the preferred action ([`1033a1c`](https://github.com/mateo-m/empo-app/commit/1033a1cb041a1873016f47b3a490727b15ac4601))
- Allow cancel/delete button on importing games in list view ([`ea1543c`](https://github.com/mateo-m/empo-app/commit/ea1543c0d9c45b1d03a1281dc015af575768fbfa))
- Neutralize tint bleed on quit alert and make Quit the preferred action ([`446392b`](https://github.com/mateo-m/empo-app/commit/446392bc550d24138eae87efbf24ed9a5c932c0b))
- Remove synthetic loading delay, scale exit animation by elapsed time ([`008031d`](https://github.com/mateo-m/empo-app/commit/008031dcc7caa47826eb3d1d93c6a8e035e60c2c))
- Replace deprecated APIs, remove dead code, deduplicate shared logic ([`6f058a0`](https://github.com/mateo-m/empo-app/commit/6f058a09e39d8d03f6926f73c1676ab5b3c37e18))
- Use window safe area for controls, smart reset animations ([`b15b3f7`](https://github.com/mateo-m/empo-app/commit/b15b3f79abcbe8228da3d8ba76b52b8825694f36))
- Darken edit zone background for better control visibility ([`902f351`](https://github.com/mateo-m/empo-app/commit/902f35156daf2923932d529e628c90b4c6447e8b))
- Make reset button prominent in reset controls alert ([`2b69c71`](https://github.com/mateo-m/empo-app/commit/2b69c7113002e00b386c42ff116208e21c249023))
- Record play time before clearing selectedGame, add hero card to list view ([`2a84f3d`](https://github.com/mateo-m/empo-app/commit/2a84f3df1eb4ddcae2ec530ab8b7f1b1c5c3a662))
- Clamp debug overlay to safe area on drag and rotation ([`fabed03`](https://github.com/mateo-m/empo-app/commit/fabed032470c05994c9db39fa115e62abd7e1e7a))
- Stub win32 dll loaders and ruby 1.8 encoding gaps for rgss compat ([`512e275`](https://github.com/mateo-m/empo-app/commit/512e27585fb7942634fe6dcbaee473562cea9f38))
- Harden rmxp compat and hang recovery across games ([`5ae0bf3`](https://github.com/mateo-m/empo-app/commit/5ae0bf3f2688652306ebfd7b4c70e24343ddbeca))
- Audit cleanup - crash fixes, hot path log skip, stub corrections ([`1fa7442`](https://github.com/mateo-m/empo-app/commit/1fa7442345ec006707c6459e52b92ce4d490a32c))
- Audit batch 2 - movie uaf, structured task sleeps, quit-and-play race ([`624dcdc`](https://github.com/mateo-m/empo-app/commit/624dcdc997cc8d5be8a3605671f87ff31a2584f6))
- Gate selectGame on engine teardown via continuation ([`3c51f43`](https://github.com/mateo-m/empo-app/commit/3c51f432d89c3ec3a6197d12542de78914fc2bcc))
- Keep relative paths relative in ios normalizepath ([`0a40f28`](https://github.com/mateo-m/empo-app/commit/0a40f2898c802fedb50d10f98f43546175ef981e))
- Drop zip escape-prefix check that false-positived on device ([`a2dfd18`](https://github.com/mateo-m/empo-app/commit/a2dfd183c3419285bb1658112abed836224049db))
- Snapshot capture uses copy-based bridge api ([`372a215`](https://github.com/mateo-m/empo-app/commit/372a21538da5fe5192d92284ecbaf5eea68e189d))
- 7z import progress no longer flashes full on first entry ([`3068651`](https://github.com/mateo-m/empo-app/commit/3068651a6c0b493ac3e2e765dbb9633b062532e1))
- Normalize '../' segments for relative paths on ios ([`aafa793`](https://github.com/mateo-m/empo-app/commit/aafa7935213860d82d66ff3b6a0f79303e856a17))
- Mkxp.json parser crashes on crlf line endings ([`4107bdb`](https://github.com/mateo-m/empo-app/commit/4107bdb66c01110545161c6c6c4b37978a906ad2))
- Check supported rgss version dynamically via engine bridge ([`c4e56db`](https://github.com/mateo-m/empo-app/commit/c4e56dbe295b672eb887323f9b07f97efa132ffd))
- Hero transition targets the tapped source, not always the continue card ([`fb7f0e4`](https://github.com/mateo-m/empo-app/commit/fb7f0e4f40f0eb608069e87eb53cfe51fdec89a2))
- Hero card placeholder ignoring color scheme ([`a8f2a55`](https://github.com/mateo-m/empo-app/commit/a8f2a557b9b8e1c2016a7a7798c0a539858e3ab6))
- Pin player glass controls to dark color scheme (#9) ([`52f0c1c`](https://github.com/mateo-m/empo-app/commit/52f0c1cf6c5995b4a9178d9f35ec3185ee47708e))
- Gate empty state on validation, handle disk space, show progress and artwork mid-import (#19) ([`a5a21ed`](https://github.com/mateo-m/empo-app/commit/a5a21edc16ca6029ed7a6d9e99c561929b2dc4bf))
- Pokemon uranium name-entry shows virtual keyboard on ios (#24) ([`0546a9e`](https://github.com/mateo-m/empo-app/commit/0546a9e0f41746f6c5faac7eb42e9b05c0f0910d))
- Don't map jgp enablePostloadScripts so reborn's compat shims stay active (#29) ([`d0cd256`](https://github.com/mateo-m/empo-app/commit/d0cd25655497f0521c726f12a65e726c48271e79))
- Retain pokemon windowskin across setSkin + memory overlay (#30) ([`76cd17d`](https://github.com/mateo-m/empo-app/commit/76cd17db88099522374462e97ce802939b4b0768))
- Snapshot developer mkxp.json from game folder, not our generated output ([`56eac43`](https://github.com/mateo-m/empo-app/commit/56eac43fa8fb37519dcfb3ee8cab38310810b698))
- Move multi-select entry to search row to clear ImportButton ([`e19ad1e`](https://github.com/mateo-m/empo-app/commit/e19ad1e1b726f846865be3392767098f488dae59))
- Keep search/sort visible in selection mode, hide delete button until something is selected ([`e4fcdb2`](https://github.com/mateo-m/empo-app/commit/e4fcdb2936d41582c6cf20019d5566e02a1957d9))
- Derive getRegion from system locale ([`b6570ba`](https://github.com/mateo-m/empo-app/commit/b6570bac72b0938001f366fdb233888616c680b8))
- Import races, ini encoding, progress contrast, mid-extract artwork stability (#32) ([`9d214da`](https://github.com/mateo-m/empo-app/commit/9d214da3ca727124d215de31b660cabfe8eb5dc2))
- Route Kernel#print to debug log instead of message box (#34) ([`1eee3d9`](https://github.com/mateo-m/empo-app/commit/1eee3d9f1d09249f55a9f02615fc7edcccdea675))
- Support Hash-form @prioautotiles in modern PE forks (#35) ([`24fad14`](https://github.com/mateo-m/empo-app/commit/24fad141fec4daa5f7e57bcc99694c5b8dc60734))
- Unify banner-less placeholder across loading view and info sheet ([`a956bba`](https://github.com/mateo-m/empo-app/commit/a956bba32bf6fd869a77046c75ab8c3114bcba1d))
- Replace exit(0) with manual-close instructions per app store guideline 2.5.1 ([`10f8f7c`](https://github.com/mateo-m/empo-app/commit/10f8f7c0d0dbbf68eceae89f18691689e2e89ad7))
- Clear swift 6 isolation and async-iterator warnings ([`c610a81`](https://github.com/mateo-m/empo-app/commit/c610a8119ed76d0770d2763f3004788e8ac293fb))
- Sync fast-forward toggle from engine bridge state on resume ([`64f751f`](https://github.com/mateo-m/empo-app/commit/64f751f6e524df041f8910b68d7bc515dee3dd47))
- Install git BEFORE actions/checkout in swift container (#54) ([`10282f0`](https://github.com/mateo-m/empo-app/commit/10282f0250d406e8b4d5422f627d40f8d36218af))
- Point SwiftLint at swiftly's sourcekitd on Linux (#56) ([`037333b`](https://github.com/mateo-m/empo-app/commit/037333bcbefba0e8b6510825cbcb997727e59f44))
- Resolve swiftly wrapper to real toolchain (#57) ([`95de7c2`](https://github.com/mateo-m/empo-app/commit/95de7c2d84f2e593ac7bc024c5beff964e4b31c3))
- Find sourcekitd by walking swiftly toolchains dir (#58) ([`e9add9b`](https://github.com/mateo-m/empo-app/commit/e9add9b1bb840ada6d41ea07b94cece3f3a29b58))
- Gitignore node_modules, remove from tracking ([`412732e`](https://github.com/mateo-m/empo-app/commit/412732ec67f99dcf66886e5d39993448789ae4a3))
- Build break in InterleavedRows multi-trailing-closure call (#64) ([`a97976b`](https://github.com/mateo-m/empo-app/commit/a97976b37096eccaef3f21f7d9aff21926ab4f8f))
- Disable SDL2_image samples to unblock iphoneos build ([`7e21d3f`](https://github.com/mateo-m/empo-app/commit/7e21d3f3555b0ef610cf1bbdb8b797495eceb4f0))
- Embed entitlements blob so naive resigners (esign) keep document picker working ([`70a6f3e`](https://github.com/mateo-m/empo-app/commit/70a6f3eab14fb29465ced896d49749bbe7aedb38))
- Pick documents via asCopy so naive resigners (esign, feather) work ([`4e71d79`](https://github.com/mateo-m/empo-app/commit/4e71d794acb2a26848c77a659bb12d475597c14b))
- Keep c++ rtti visible in merged.o so engine exceptions reach the binding catch ([`288e6e3`](https://github.com/mateo-m/empo-app/commit/288e6e3994abc163ba533bda401a662efacf030e))
- Add shared scheme so xcodegen output works in xcode out of the box ([`3e1044a`](https://github.com/mateo-m/empo-app/commit/3e1044ad5c41a861f879356b3759d3a25c1d6f1a))
- Adopt modern codesign flags for better resigner compatibility ([`297f368`](https://github.com/mateo-m/empo-app/commit/297f3685404588160f92253a6645b2e8f7b2396b))
- Drop hardened runtime flag, dyld refuses to load it on ios ([`c26b596`](https://github.com/mateo-m/empo-app/commit/c26b596585911bce6f123a2f3e85c3cdd8425800))
- Pac-free setjmp/longjmp for ruby 1.9 fiber switching ([`e068ebc`](https://github.com/mateo-m/empo-app/commit/e068ebcfdf8bf3f814c57d31b08d47473b3c9320))
- Default to ruby 3.1 + syntax-transform for legacy-grammar games ([`c4d4dbd`](https://github.com/mateo-m/empo-app/commit/c4d4dbd55b8ef96c7c177527d06753390d9b87d7))
- Keep shipped-version sniff, remap 1.x to 3.1 at dispatch time ([`024eb0c`](https://github.com/mateo-m/empo-app/commit/024eb0ccd25748868d659c1dd900e10eb8552fac))

### Chores

- Update README ([`1fb5b86`](https://github.com/mateo-m/empo-app/commit/1fb5b86d47a0aa412bb2e6f7bd701385d29939eb))
- Add git submodules for forked deps with build-time patch application ([`2276aef`](https://github.com/mateo-m/empo-app/commit/2276aeffd8b84a678278c2365a24a753a8b68149))
- Ignore submodule build artifacts in git and vscode ([`568280d`](https://github.com/mateo-m/empo-app/commit/568280d8177d1a19262e10c087830fc762be13b3))
- Gitignore generated git info file to avoid stale commit hash ([`f7d9785`](https://github.com/mateo-m/empo-app/commit/f7d97854e8381494ec732cd0055416d53373c8d4))
- Add post-commit hook to regenerate git info ([`11b34f5`](https://github.com/mateo-m/empo-app/commit/11b34f575ffbf31abafb835f667f87a1b340d88b))
- Add setup script and document post-clone steps in readme ([`055cb57`](https://github.com/mateo-m/empo-app/commit/055cb57f0469dfd5ff94a10ad869700a4cd83279))
- Untrack generated git info file ([`09b26b6`](https://github.com/mateo-m/empo-app/commit/09b26b6805580f3d902a6739a3f381b1e7384289))
- Move development_team into gitignored signing.xcconfig ([`a63b30d`](https://github.com/mateo-m/empo-app/commit/a63b30defc826e94af29ee8d35c1e825bae614f9))
- Replace vendored mkxp-z with submodule on own fork ([`ddf2c3d`](https://github.com/mateo-m/empo-app/commit/ddf2c3dafc27e5ea927c1b26bc5e1d94f39afe2a))
- Add privacy manifest and bluetooth usage description ([`e1ecf8f`](https://github.com/mateo-m/empo-app/commit/e1ecf8ff2e81ff2d9c5c36a2cc81a17e5afeb98c))
- Bump engine submodule ([`33fd2fb`](https://github.com/mateo-m/empo-app/commit/33fd2fbcd05dc6aad7c57929b70a3d83cdf20316))
- Bump engine submodule ([`33fd2fb`](https://github.com/mateo-m/empo-app/commit/33fd2fbcd05dc6aad7c57929b70a3d83cdf20316))
- Gitignore FUTURE.md scratchpad ([`de37347`](https://github.com/mateo-m/empo-app/commit/de373477fc3a19cd3437529a4241e1ec687202fa))
- Widen .md gitignore rule to allow docs/, ios/, and root README.md ([`d695a2f`](https://github.com/mateo-m/empo-app/commit/d695a2f21ff1c955a1e793830a92d8a425f40c65))
- Bump engine for fast-forward redraw-gate + graphics-init log ([`e7d0371`](https://github.com/mateo-m/empo-app/commit/e7d0371083c12d73d8b0cbc672ecfd0af554cdd3))
- Bump engine for resetSessionState + diagnostic logs ([`ca23d32`](https://github.com/mateo-m/empo-app/commit/ca23d321695a2ee5da7fbaf40dae7501a1de7eb8))
- Bump engine for vinemon mci shim, fmodex audio routing, const_missing hardening ([`f9a7822`](https://github.com/mateo-m/empo-app/commit/f9a78228a369ba88b69c08f089432fcdd3205006))
- Bump engine for session-reset audit ([`195e3e2`](https://github.com/mateo-m/empo-app/commit/195e3e27a4408fcc47202917d6c2c5a5d99461ad))
- Codebase cleanup pass (#38) ([`bba3691`](https://github.com/mateo-m/empo-app/commit/bba36918396551e670677d6f4520b882dc4f79f6))
- Bump engine submodule (hmode7 multi-ruby docs) (#42) ([`3f01540`](https://github.com/mateo-m/empo-app/commit/3f015401a8cd2e34947c5d1e7bdea946497d8459))
- Bump engine submodule (AUTHORS fork addition) (#46) ([`1e4c2d9`](https://github.com/mateo-m/empo-app/commit/1e4c2d93071dcdb734d19a8cd806e53d40644a51))
- Silence submodule-dirty noise on the three missing entries (#47) ([`7b14bb2`](https://github.com/mateo-m/empo-app/commit/7b14bb2d80a9a587fb329035c1bf520f7b41e228))
- Bump engine submodule (doc cleanup) (#49) ([`e397928`](https://github.com/mateo-m/empo-app/commit/e39792803ea1c864b05234ab840c46797d3957e5))
- Sync engine ([`13f76d3`](https://github.com/mateo-m/empo-app/commit/13f76d3beaf136a4053f1546da18956b8f04597d))
- Hydrate ANGLE prebuilts at build time, stop tracking (#50) ([`472a410`](https://github.com/mateo-m/empo-app/commit/472a410de2922eb78e615b1e7273f09dfef82f15))
- Tighten preBuildScripts (#51) ([`a54b76f`](https://github.com/mateo-m/empo-app/commit/a54b76fe0b287bef5b5e0d4637773d33ba6e5b23))
- Add lint + format tooling and CI workflows (#52) ([`f15df42`](https://github.com/mateo-m/empo-app/commit/f15df4270b4227c18304472f722afdd46f909100))
- Tighten lint+format configs, fix code ([`765c0c3`](https://github.com/mateo-m/empo-app/commit/765c0c38843595ae6794434ea29de78c5513f7ad))
- Audit pinned versions, switch swift+objc-cpp to Linux (#53) ([`f51bfe7`](https://github.com/mateo-m/empo-app/commit/f51bfe7a04a022f8ec17eaf6a85d18096293dcc6))
- Switch to canonical lint actions (#55) ([`e173dc4`](https://github.com/mateo-m/empo-app/commit/e173dc4c064b5d34d06c311a7a332056f2647086))
- Cache Swift toolchain across runs (#59) ([`c793865`](https://github.com/mateo-m/empo-app/commit/c793865a94a17d019ef8f5eaadcbfbc2db898b88))
- Cache npm + apt tools across runs (#61) ([`d8c9e6a`](https://github.com/mateo-m/empo-app/commit/d8c9e6a062c2e201300d23fc5f615899299142a5))
- Switch JS tools to bun, fix YAML colon parse error (#62) ([`b135a8b`](https://github.com/mateo-m/empo-app/commit/b135a8ba1df4ef028623f0d65b996afe440c178c))
- Sync engine ([`13f76d3`](https://github.com/mateo-m/empo-app/commit/13f76d3beaf136a4053f1546da18956b8f04597d))
- Polish disclaimer copy and settings credit line (#65) ([`4bf9361`](https://github.com/mateo-m/empo-app/commit/4bf936190c397bdcb951330f868d0fc1570009d8))
- Sync engine ([`13f76d3`](https://github.com/mateo-m/empo-app/commit/13f76d3beaf136a4053f1546da18956b8f04597d))
- Sync engine ([`13f76d3`](https://github.com/mateo-m/empo-app/commit/13f76d3beaf136a4053f1546da18956b8f04597d))
- Upload videos properly ([`55e4c69`](https://github.com/mateo-m/empo-app/commit/55e4c699afbae8d7d262e085db24a6b78f658a3b))
- Delete demo video ([`2a541f1`](https://github.com/mateo-m/empo-app/commit/2a541f1dc9ae7122d607a99727784dce4777ef78))
- Delete library demo video ([`23b2cea`](https://github.com/mateo-m/empo-app/commit/23b2cea635b54b9e09d69037289d8fa9ac184e9f))
- Update README ([`1fb5b86`](https://github.com/mateo-m/empo-app/commit/1fb5b86d47a0aa412bb2e6f7bd701385d29939eb))
- Bump mkxp-z-apple-mobile (nilclass id stub for pokemon flux) ([`138edfe`](https://github.com/mateo-m/empo-app/commit/138edfea103a51f04757a4784a0cfe707786a531))
- Sync ipa size after rebuild ([`93d42e3`](https://github.com/mateo-m/empo-app/commit/93d42e39a4a6daaafe25c1b29a36ad0722cbae8d))

### Documentation

- Add PATCHES.md for each modified dependency ([`76e5e38`](https://github.com/mateo-m/empo-app/commit/76e5e388770fd7d6e16301a25cb91603b0c75c66))
- Add sdl and ruby 1.8 lifecycle workarounds ([`426e1b1`](https://github.com/mateo-m/empo-app/commit/426e1b154c02bfb137f3235ef0c604d6aef5fe0e))
- Update readme and architecture docs to reflect swiftui library and ui polish ([`1513536`](https://github.com/mateo-m/empo-app/commit/151353654e041983e23a5e5d3e666771c58a17c2))
- Tighten settings descriptions to match actual behavior ([`c394e4f`](https://github.com/mateo-m/empo-app/commit/c394e4f9c4d201469f729aadc16ab6393d45ab19))
- Rewrite readme and rename ios-prefixed docs ([`79137d5`](https://github.com/mateo-m/empo-app/commit/79137d5c61c78e6169de7a503a9dc7c6451830d1))
- README rewrite + cleanup + PSDK removal (#41) ([`cd0b2d5`](https://github.com/mateo-m/empo-app/commit/cd0b2d5e1601a32daf05fdca9cbd0aa5492f33f0))
- Full cleanup + ux: delay stuck-loading message (#43) ([`9623c94`](https://github.com/mateo-m/empo-app/commit/9623c94c934ae5164bf0a42a06a5df4da37479b7))
- Add empo etymology, fix syntax-transform cross-ref, bump engine (#44) ([`559474a`](https://github.com/mateo-m/empo-app/commit/559474adbf5a68ac9162465d63219f2eabb0c9b1))
- Tighten empo etymology line (#45) ([`c11a5f9`](https://github.com/mateo-m/empo-app/commit/c11a5f9d975c3c859fae4d0f832b0393ef6457ad))
- Doc cleanup (#48) ([`103baee`](https://github.com/mateo-m/empo-app/commit/103baeebeb6a1c11338eb80927e8d7a9100e5d3f))
- Point users to releases page for prebuilt ipa ([`490c7c1`](https://github.com/mateo-m/empo-app/commit/490c7c10a9b496f185012847b8cd6e3e3fef87ec))
- Add demo videos + screenshots, refresh multi-ruby doc ([`3ccc0e5`](https://github.com/mateo-m/empo-app/commit/3ccc0e5f2052efcbe6e37c01ce53b08b2315573c))
- Shorten demo section captions ([`4d8921b`](https://github.com/mateo-m/empo-app/commit/4d8921ba3efc0ca75c32c767f674e8d35406e096))
- Add empo icon at the top ([`1da1c27`](https://github.com/mateo-m/empo-app/commit/1da1c278b74de665282b5f63feafa16e763979fe))
- Center status badges under hero ([`5cfe114`](https://github.com/mateo-m/empo-app/commit/5cfe114ee69c4cf266be954a3ed2fac64f0729f6))

### Features

- Initial ios port of mkxp-z with touch controls ([`533358c`](https://github.com/mateo-m/empo-app/commit/533358c9ea09dab523ddd50b59e6d37a66f4fa05))
- Add README ([`8e021a7`](https://github.com/mateo-m/empo-app/commit/8e021a71e7c4bbbd575b2be8412033e83343e63f))
- Add game library, return-to-library, and portrait gameplay ([`c11898d`](https://github.com/mateo-m/empo-app/commit/c11898d6117545997b61b2aaf1413ee24fe97fee))
- Abstract sdl out of touch controls, persist gl context across sessions ([`c5f806b`](https://github.com/mateo-m/empo-app/commit/c5f806b21508a89950161c57b785dc906dfbe9dc))
- Add hero zoom animation between library and game ([`93ac895`](https://github.com/mateo-m/empo-app/commit/93ac89517a2ee5c17b420e9edb30ff1211fc7ea6))
- Add game card, import validation, zip extraction, and cancellable imports ([`134fc58`](https://github.com/mateo-m/empo-app/commit/134fc584f21613bd0b20f7d695d76fbfa6394711))
- Add settings view with title position and debug mode toggles ([`d56af0c`](https://github.com/mateo-m/empo-app/commit/d56af0cd115052c717895f65285d13e522e0900d))
- Configurable log retention limit in settings ([`b043449`](https://github.com/mateo-m/empo-app/commit/b04344932c064e515dd9a79ff04a5d243695fac3))
- Ui polish with liquid glass, morphing import button, and theme system ([`30bb06e`](https://github.com/mateo-m/empo-app/commit/30bb06e0dd120a7f91071c39e5afaf22dfcb123b))
- Add game status enum to surface invalid imports in library ([`850a7f6`](https://github.com/mateo-m/empo-app/commit/850a7f683497920c5361501a104a955c6ee265f5))
- Add vwrap tileset fix for pokemon essentials games ([`0faf908`](https://github.com/mateo-m/empo-app/commit/0faf9084d93d8791fc57a273fa1d48d1efc7be06))
- Add experimental features system with game quit toggle ([`56df5cb`](https://github.com/mateo-m/empo-app/commit/56df5cb4a1e27f6a3929734e2e0b5d932dc9cf55))
- Add search bar, grid/list toggle, and list mode with morphing status indicator ([`024031b`](https://github.com/mateo-m/empo-app/commit/024031b159c3bd0c1eba1776bd333e3e019fc384))
- Add per-game settings with speed multiplier and fix rotation viewport ([`a097cb0`](https://github.com/mateo-m/empo-app/commit/a097cb0f22fa31d2824691df2a16f827b107bf4a))
- Expand per-game settings and add viewport bounds debug tool ([`7f76282`](https://github.com/mateo-m/empo-app/commit/7f76282812a500fc73c905282736009d13590e7b))
- Add game info view with metadata, play time tracking, and inline editing ([`1a107c8`](https://github.com/mateo-m/empo-app/commit/1a107c89bb3856fe69996688378228c8906a217e))
- Add pause/resume with manual and background pause modes ([`474d78f`](https://github.com/mateo-m/empo-app/commit/474d78f5251c8cc4b146f073fab0b47ba13e232c))
- Add haptic feedback settings and wire up game controls ([`2718ba4`](https://github.com/mateo-m/empo-app/commit/2718ba4f7afcd22e7552792f1570dbc5b1d9c67f))
- Add pixel art dither pattern to splash screen ([`8e91645`](https://github.com/mateo-m/empo-app/commit/8e916452f6542254dbe959c511b3366313f348df))
- Add primary, secondary, and outline button style variants with size options ([`2e5127f`](https://github.com/mateo-m/empo-app/commit/2e5127f3a8b84fbbfbff916b14f5df84ca92a571))
- Staggered empty state animations, import button morph, splash always-white text ([`d738d76`](https://github.com/mateo-m/empo-app/commit/d738d76a0752664362ea5c4af364d61994f1209b))
- Crash recovery and warning fixes for simulator GL context failures ([`87631b0`](https://github.com/mateo-m/empo-app/commit/87631b03be5ba1c26083698a9cd4faa0c800cbb3))
- Redesign game controls with glass visuals, edit zone, and staggered transitions ([`6658f37`](https://github.com/mateo-m/empo-app/commit/6658f37d6031ddd7d8c58be9ea1dfe221dd8f5c0))
- Add button sheet with categorized keys, animate new controls on insert ([`81110d5`](https://github.com/mateo-m/empo-app/commit/81110d5498cf07cb8304b6f05737a82783219e04))
- Add setting to toggle continue playing card ([`f7bc434`](https://github.com/mateo-m/empo-app/commit/f7bc434d5de1b9e170edabdc875618cecee396dd))
- Add library sorting by title, play time, size, and recency ([`185c0d1`](https://github.com/mateo-m/empo-app/commit/185c0d1842166c7651933bf28249fc823abcbd66))
- Add play/resume/quit actions to game context menu ([`ba34080`](https://github.com/mateo-m/empo-app/commit/ba34080f52cb3848de6c1ca48638822217b4ea4f))
- Integrate upstream ANGLE with retina fix and renderer enum ([`d785e37`](https://github.com/mateo-m/empo-app/commit/d785e37f904b0786a2edff350cf2a22bacddcefc))
- Add renderer setting with hot-swap and restart pill ([`e6e34fd`](https://github.com/mateo-m/empo-app/commit/e6e34fda34ab90a249a0cc61078caddd58406cf5))
- Add 7z and rar import support via libarchive ([`9853f6b`](https://github.com/mateo-m/empo-app/commit/9853f6b79cf91fac73df747e1badf7d0c177a166))
- Recover from rgss thread hangs by force-quitting the app ([`49f003a`](https://github.com/mateo-m/empo-app/commit/49f003ad265218c3d12790347e48d9afb2dbf9dc))
- Add first-launch disclaimer over splash ([`3f5fe27`](https://github.com/mateo-m/empo-app/commit/3f5fe27f05589a39d6d5148fba86efd95e3f5af5))
- Add quit-to-library escape on loading view ([`565928f`](https://github.com/mateo-m/empo-app/commit/565928f47df2006dee59f018c7eac84bae0d9407))
- Hard-deadline force-quit from loading-view escape hatch ([`c9d7c5c`](https://github.com/mateo-m/empo-app/commit/c9d7c5c9f22eeb77d9277819fba1b49c8b6610d6))
- Add tips system and replace edit chips in game info ([`53eac92`](https://github.com/mateo-m/empo-app/commit/53eac92ec8777cfe14dffaf5648be995664839e4))
- Add about section with licenses, privacy, and issue links ([`1ca4dab`](https://github.com/mateo-m/empo-app/commit/1ca4dab3ca950f38373feb0d579fbe9c3bb49a9f))
- Portrait overlay layout fallback for tall game rects ([`730a255`](https://github.com/mateo-m/empo-app/commit/730a2555343c1b3c1b2634cd14b6453f71f7b2c9))
- Enable debug logs by default ([`409419f`](https://github.com/mateo-m/empo-app/commit/409419fea914a92fe2e8c51ace7723a425b58dea))
- Show ruby version in debug overlay ([`8276c7d`](https://github.com/mateo-m/empo-app/commit/8276c7d805f314a602ab18c819eb33867da3e71d))
- Show build info sheet when tapping version in settings ([`adc9c03`](https://github.com/mateo-m/empo-app/commit/adc9c03497a55d8c8d0984038c9cea700652e113))
- Opt in to ios game mode ([`c68683f`](https://github.com/mateo-m/empo-app/commit/c68683f3911e1210393651219d87e038034dd8b9))
- Per-game controls layout (#8) ([`4eb1e28`](https://github.com/mateo-m/empo-app/commit/4eb1e28a576aebe1f9cf5245b60a87f9d20e6f2d))
- Extract game icon from .exe as primary artwork source (#20) ([`0a16eac`](https://github.com/mateo-m/empo-app/commit/0a16eac8930e9586c96b7b09cb6cc58f1538521a))
- Replace image-source action sheet with content-sized bottom sheet (#21) ([`5b6cf99`](https://github.com/mateo-m/empo-app/commit/5b6cf9983909aa18e302b8b61f3743b03116d2a6))
- Add cheats toolbar button with joiplay-compat menu (#25) ([`3d8f5ab`](https://github.com/mateo-m/empo-app/commit/3d8f5ab185b462483053927f72a5b87d4d106b86))
- Bump mkxp-z with joiplay nil safe-stubs + pokemon graphics compat (#26) ([`1f50e31`](https://github.com/mateo-m/empo-app/commit/1f50e3110b151db3536be936f08cf72c9c684bfd))
- Register mkxp-z patcher.cpp in xcodegen project spec (#27) ([`d65e672`](https://github.com/mateo-m/empo-app/commit/d65e67262a2b8c35e15044ffa7e0a14b4a04d57d))
- Import joiplay jgp archives with manifest-seeded settings and ruby 3 detection (#28) ([`d2c0fc5`](https://github.com/mateo-m/empo-app/commit/d2c0fc51d9a87a3d076b8dfa6c87c97925c3f134))
- Expose ruby compatibility picker per game; auto-redetect on launch ([`b3f313d`](https://github.com/mateo-m/empo-app/commit/b3f313d43a107530a3185083108e99da535db15d))
- Ios keyboard bridge for in-game text entry; route uitextfield typing to sdl_textinput ([`4761a5b`](https://github.com/mateo-m/empo-app/commit/4761a5bd7c59125924416471819cdde0edf22ccd))
- Bundled patcher distribution + EmpoState managed config dir ([`794a4bd`](https://github.com/mateo-m/empo-app/commit/794a4bdaa8866454915cba6331b15bcd00f3c822))
- Route syntaxTransform via bridge, typed enum, with auto-detect picker label ([`596a94e`](https://github.com/mateo-m/empo-app/commit/596a94e49a8adfc6f4e1aaedd4f8d6e8801dc523))
- Polish pass — sheet titles, unified artwork, overlay text shadow, multi-select ([`1496b11`](https://github.com/mateo-m/empo-app/commit/1496b112a7c0babf207e057b23415d68c4bce11c))
- Per-game on-screen-keyboard toggle, language-code locale, hero card glass gradient, hero card sizing tweaks ([`6225aaf`](https://github.com/mateo-m/empo-app/commit/6225aaf26adf48a22e267a1243e152a83f328853))
- Default In-game keyboard ON for Pokemon Essentials games ([`81ac7d0`](https://github.com/mateo-m/empo-app/commit/81ac7d02eb96866000634f15eda16b6dfbf9b43f))
- Replace hand-coded shapes with smallbits pixelated icons ([`eb4109c`](https://github.com/mateo-m/empo-app/commit/eb4109c1f20aac8b6df64d9579ddb8655915ecf1))
- Swap apple openal for openal-soft (#33) ([`2a1b48f`](https://github.com/mateo-m/empo-app/commit/2a1b48fd73b0c1038ced0b2bdf3177ffdc925f44))
- JoiPlay parity sprint - 5 preload/postload patches (#36) ([`78a3791`](https://github.com/mateo-m/empo-app/commit/78a3791f45d5c249e63b43a3d1812b0321e8482a))
- Exclude Documents/Games from iCloud backups ([`b206f5c`](https://github.com/mateo-m/empo-app/commit/b206f5c34c785e283e2b0582fcc1f6d49913d349))
- Default buttons to z/enter/b/escape (was a/b/shift/esc with redundant esc) ([`d34a5a6`](https://github.com/mateo-m/empo-app/commit/d34a5a66b556f91b30f344311f52f58f2ab970f9))
- Per-orientation layouts (portrait + landscape stored independently) ([`aceac67`](https://github.com/mateo-m/empo-app/commit/aceac67c75ae3ebcfd336407a7dc5432e6acb864))
- More-menu sheet + fast forward toggle; trim toolbar; new edit/debug icons ([`a5926b5`](https://github.com/mateo-m/empo-app/commit/a5926b556b49815290946f41805dbc408be3f2d5))
- Fast-forward via toggle+multiplier in game settings; menu sheet sized to content; rename to Menu ([`2f103b1`](https://github.com/mateo-m/empo-app/commit/2f103b1404775e795cf410f9883dda066d5b1063))
- Restart-required hint; render-scale picker; persist via applyToconfig in save() ([`b67b5a4`](https://github.com/mateo-m/empo-app/commit/b67b5a4a2822a7749a62c407de95b17ceaaa36b9))
- Translucent menu sheet; group pause+quit with game name; fast-forward resume sync ([`fad2e67`](https://github.com/mateo-m/empo-app/commit/fad2e67812710bebc8796785a3b60fa43ca7b7d3))
- Per-hint icon override ([`505c8a2`](https://github.com/mateo-m/empo-app/commit/505c8a2c0ca89439f51798bf0dfd19128e6093f3))
- Named-field restart hint; translucent pinned banner with slide-in transition ([`d2f2b97`](https://github.com/mateo-m/empo-app/commit/d2f2b97e96f7c6d5799366f865ae7d604ffbe50b))
- Detect bundled ruby 3 by binary content scan + fpk presence ([`14e36f7`](https://github.com/mateo-m/empo-app/commit/14e36f7eaefe4e2587fcacb17f250b91f76e3271))
- Show rgss and ruby versions in game info runtime section ([`33f700d`](https://github.com/mateo-m/empo-app/commit/33f700da3b6091ce9f15be7709004fe90edf6a25))
- Multi-Ruby native dispatch (1.8 / 1.9 / 3.0 / 3.1) ([`7a8de48`](https://github.com/mateo-m/empo-app/commit/7a8de48b99e7bd26bf000a38d6faa36fd886a78b))
- Add maker credit at the bottom of the sheet (#63) ([`a945ab0`](https://github.com/mateo-m/empo-app/commit/a945ab02a4071f2a16309fa1be973278d563ef5b))
- Add app icon ([`142560d`](https://github.com/mateo-m/empo-app/commit/142560de4d7440b2916e24f25cc1ca01e2e33e14))
- Swap controller glyph for empo mark ([`aa1eca6`](https://github.com/mateo-m/empo-app/commit/aa1eca64e8f5cb11178c16feb16b7560822505ce))
- Add empo mark to header ([`ce0834b`](https://github.com/mateo-m/empo-app/commit/ce0834b3d01336fc93f34587bc6b01b6f1d68f81))
- Show empo mark above wordmark, drop title shadow ([`1f6efd1`](https://github.com/mateo-m/empo-app/commit/1f6efd1e3a5f15f3346a5a4ce58706c26b4f0d92))
- Add github and twitter links to about section ([`984872a`](https://github.com/mateo-m/empo-app/commit/984872a0b419f0e851493d081f0fa21847618bd7))
- Show error message with github link after dismissal ([`f3fe61c`](https://github.com/mateo-m/empo-app/commit/f3fe61c9a20b7948ab286e237d7ccc670fb2c2c1))
- Real ruby 1.9 fibers + drop ruby 3.0 + syntax-transform ui ([`c93a32d`](https://github.com/mateo-m/empo-app/commit/c93a32d153f48a5cb21e84e84f1c66673dffe2bb))
- In-app update checker for sideload + altstore source manifest ([`41df4a5`](https://github.com/mateo-m/empo-app/commit/41df4a5f17609b6212ddc8aebb6d92dc8bca305b))

### Other

- Improve empty state transition with spring animation and full fade ([`98f07ff`](https://github.com/mateo-m/empo-app/commit/98f07ff223678e783095744ae234dfb13fb1ec16))
- Add brand color palette, list view swipe actions, and regroup game settings ([`dc8e7a5`](https://github.com/mateo-m/empo-app/commit/dc8e7a597f2be98bfc9c04c21700bad8b311f8e5))
- Smooth loading/resume transitions with snapshot overlay and dissolve ([`868713e`](https://github.com/mateo-m/empo-app/commit/868713e829c233ede2bbf9be1f6b325ea4d8091a))
- Fade in controls and toolbar when resuming from pause ([`ef1dcc3`](https://github.com/mateo-m/empo-app/commit/ef1dcc3a050a64e0818799f5668c7af96aff2f74))
- Add design system tokens, fix light-mode readability, and complete ui audit ([`9c2911c`](https://github.com/mateo-m/empo-app/commit/9c2911c4583c497bb4350b1b40177930cdf6f641))
- Playful animations for splash, empty state, import button, and loading view ([`59b12fe`](https://github.com/mateo-m/empo-app/commit/59b12fe60aa059cb33449d7fb81f567f1f3cd74f))
- Add progressive frosted glass blur to library header ([`5188856`](https://github.com/mateo-m/empo-app/commit/518885635f9004ecde902fd8d6381175210f8bd9))
- Wire version vars and add release script ([`d94dfff`](https://github.com/mateo-m/empo-app/commit/d94dfff54011e509508a0423dbc7f031d79b9944))
- Bump submodule for angle rotation layer fix ([`f51b3ef`](https://github.com/mateo-m/empo-app/commit/f51b3ef0ca14c5fc5984ce1eaea21c94cc65ca62))
- Bump submodule to drop mkxpz_legacy_ruby ([`fabcd04`](https://github.com/mateo-m/empo-app/commit/fabcd049fd328f4b254f8528a45b9f0d39198ccd))
- Add branch and default-branch fields to gitinfo.generated ([`995a2fa`](https://github.com/mateo-m/empo-app/commit/995a2fac5670800fa0100f81f64d7cd93d60b2e2))
- Bump for cross-session alias cleanup ([`777f6b9`](https://github.com/mateo-m/empo-app/commit/777f6b94c9479e7cbe8f210499d378dd43d0ab56))
- Anchor toolbar top-right, dismiss keyboard on outside tap ([`0619ebb`](https://github.com/mateo-m/empo-app/commit/0619ebb243411fd8c526e9286096c89fd0965fc2))
- Bump to refactor/engine-host (#5) ([`b36a7ae`](https://github.com/mateo-m/empo-app/commit/b36a7ae24b6d500338a6fa973028ee5346bb8ff2))
- Neutral outline toolbar, start dimmed, add IconButtonSize.sm ([`54df3e3`](https://github.com/mateo-m/empo-app/commit/54df3e3e13e659d047f292d7c34f0b41219d4470))
- Wire hmode7 port into xcode project and bump mkxp-z submodule ([`e857ec7`](https://github.com/mateo-m/empo-app/commit/e857ec7c03f00426c6ed457a573a45d06888cab7))
- Bump mkxp-z submodule for hm7 sscreenbitmap fix ([`b2233b0`](https://github.com/mateo-m/empo-app/commit/b2233b050540500bcf54bac3a4abc1b7d204f13e))
- Bump mkxp-z submodule for hm7 surface v1.2.1 adapter ([`1eb1881`](https://github.com/mateo-m/empo-app/commit/1eb18813b670d8dc810d22b2d818a7c28a7c96ab))
- Bump mkxp-z for hm7 fixnum-tagged params fix ([`477aefb`](https://github.com/mateo-m/empo-app/commit/477aefb939a7536f511f0c3f6b2b254da3425a13))
- Bump mkxp-z for hm7 render pipeline fixes ([`9c346d0`](https://github.com/mateo-m/empo-app/commit/9c346d0fea48d36fa96072465df8ba8a050e0afe))
- Add prebuild verifier for hmode7 submodule staleness ([`e09f3c4`](https://github.com/mateo-m/empo-app/commit/e09f3c458ba5d49f0f66322b3b37b3ef366bb3e4))
- Bump mkxp-z for hm7 bush-region fix and diag cleanup ([`5f85e3a`](https://github.com/mateo-m/empo-app/commit/5f85e3a5c4a11e4e1376315a4043f00337895ca3))
- Bump mkxp-z for hm7 diag cleanup ([`60f176e`](https://github.com/mateo-m/empo-app/commit/60f176e56f82d7ae817f4ac46a0ae64c635ec212))
- Bump mkxp-z for hm7 sprite guards ([`6205969`](https://github.com/mateo-m/empo-app/commit/6205969a5b9a83dba7d428a5fb7a38da5d0d5a6d))
- Bump mkxp-z for shim private-initialize fix ([`a2bda8a`](https://github.com/mateo-m/empo-app/commit/a2bda8a12d4814dfd21a3208b3fdd694673ee6c4))
- Bump mkxp-z for final shim cleanup ([`b3dc310`](https://github.com/mateo-m/empo-app/commit/b3dc310c0dbfd0e2c7de678454284b296aec3bab))
- Bump mkxp-z for final handoff ([`12d313e`](https://github.com/mateo-m/empo-app/commit/12d313ec58bc20bb761db86906aa802c378ce5d0))
- Bump mkxp-z for handoff known-limitation doc ([`05d3fe3`](https://github.com/mateo-m/empo-app/commit/05d3fe32e61c48697371c98750f36f46ca50e26b))
- Bump mkxp-z for spec-faithful revert ([`1dd7526`](https://github.com/mateo-m/empo-app/commit/1dd7526697e6df697da1f0dea41b1ab7c6529a4d))
- Bump mkxp-z for hm7 wall layer selection fix ([`a9e402f`](https://github.com/mateo-m/empo-app/commit/a9e402f34efc72e42c02e69ef2d55a011f802054))
- Bump mkxp-z for V1.4 detection boundary ([`fa0a2bd`](https://github.com/mateo-m/empo-app/commit/fa0a2bd685c2c34ae1b4349fd8d92f0ff464db4d))
- Bump mkxp-z for hmode7 readme cleanup ([`6da1328`](https://github.com/mateo-m/empo-app/commit/6da13289ccaba845e36c7fe6a88cbcc50f381e10))
- Bump mkxp-z for hmode7 per-frame upload optimization ([`21331dc`](https://github.com/mateo-m/empo-app/commit/21331dc12be972a9ee80f9a86866b8579d0cbea3))
- Bump mkxp-z for case-insensitive archive + insurgence region fix ([`88f7631`](https://github.com/mateo-m/empo-app/commit/88f76311938b6966bd3b277a6942a8ebe15296ca))
- Bump mkxp-z for hmode7 shim cross-session reinstall ([`793ef0c`](https://github.com/mateo-m/empo-app/commit/793ef0cff474532f3918fa236bf2c5303f8e5483))
- Bump mkxp-z for cheat-menu guard fix (reborn new-game crash) ([`16b3d37`](https://github.com/mateo-m/empo-app/commit/16b3d3722a61e8d24ab95f7db3de15019a3e326b))
- Bump mkxp-z for string aset legacy-idiom regression fix ([`764cd69`](https://github.com/mateo-m/empo-app/commit/764cd697504d67ad3e25166b4bebc0cb67b41aef))
- Bump mkxp-z for if session-2 viewport regression fix ([`1760739`](https://github.com/mateo-m/empo-app/commit/1760739dbbefd1327e553545c3419272837451d9))
- Bump mkxp-z for alstream underrun-replay improvements ([`2bdfd30`](https://github.com/mateo-m/empo-app/commit/2bdfd307d9033fa575ce914a38ce4aeecaf5c65a))
- Screen-blend hero halo, clean textShadow, header Select icon, floating destructive bulk-delete ([`bda5de2`](https://github.com/mateo-m/empo-app/commit/bda5de2ab390592d58ec6ce1ddf5ed7438b8c7d9))
- Sort grouping, contextual select, artwork shadows, indicator blend-mode (#40) ([`5f701af`](https://github.com/mateo-m/empo-app/commit/5f701af09f4da1d57b0054ef1219b96a116666ce))
- Dispatch follows detection verbatim; debug 1.9 corruption upstream ([`83c68de`](https://github.com/mateo-m/empo-app/commit/83c68de438d0b29f944f6225f9955201299fd60d))

### Performance

- Add NSCache-backed image cache for game artwork ([`f3b7fb4`](https://github.com/mateo-m/empo-app/commit/f3b7fb450792c47625c77319d258872b77417c43))
- Replace FPS samples array with ring buffer, load metadata once ([`8aad7d6`](https://github.com/mateo-m/empo-app/commit/8aad7d6cc630b2a04b26aa67afabac8d6400e60a))
- Cache gamesDirectory and ISO8601DateFormatter ([`5b0721f`](https://github.com/mateo-m/empo-app/commit/5b0721f1fdbf5edb4c3bc4729b036e93b0e636a2))
- Cache parsed game title during import to avoid redundant INI reads ([`20fb259`](https://github.com/mateo-m/empo-app/commit/20fb2592be54fdc1c929f4ea37ee3b3010512faa))
- Narrow GameCard observation to titlePosition only ([`7e59cad`](https://github.com/mateo-m/empo-app/commit/7e59cadea687800d37def7841d19fcddd582f762))
- Cache filteredGames and columns, fix gradient seam on rotation ([`097f03a`](https://github.com/mateo-m/empo-app/commit/097f03aa549d7434f88c5a2bf7d84d3e228cd42b))

### Refactor

- Migrate player view from uikit to swiftui ([`f4b5e02`](https://github.com/mateo-m/empo-app/commit/f4b5e02b6bc32948202e9f1d3f2b7d2a6ba6d806))
- Add keyboard accessory bar safe area stub ([`4154f55`](https://github.com/mateo-m/empo-app/commit/4154f55a2acff8c03b6f143d1c4ad5a871c32352))
- Organize source into feature-based directories ([`5cd1917`](https://github.com/mateo-m/empo-app/commit/5cd19178eeb091409765c5f4dce094a071cacf30))
- Split game-specific patches from engine compatibility layer ([`a316164`](https://github.com/mateo-m/empo-app/commit/a3161649414946c3c2533db9497cfb00cb117f23))
- Migrate from ObservableObject to @Observable macro ([`60e92d1`](https://github.com/mateo-m/empo-app/commit/60e92d1023a3d84b4aaea430b0fe84a944af7935))
- Replace timer-based polling with bridge callbacks ([`1203e9c`](https://github.com/mateo-m/empo-app/commit/1203e9c1bc1f3b0d36663cc64d5478b7466c87a8))
- Use native list sections and fix banner layout in game info view ([`715643e`](https://github.com/mateo-m/empo-app/commit/715643ee2620fd3c32feea8c2e2840f0e8c9ccb3))
- Use listSectionMargins for full-bleed banner in game info view ([`d951db8`](https://github.com/mateo-m/empo-app/commit/d951db82c80ffcd5d487880d95afa75c86e6c7be))
- Extract movie playback, shared ui components, and deduplicate patterns ([`86e8734`](https://github.com/mateo-m/empo-app/commit/86e87345be616b8d7cfe1de4ac7ea7e6b987dbe1))
- Split AppState into AppState and EngineState ([`958e914`](https://github.com/mateo-m/empo-app/commit/958e9144c794b9c7f37aed6016a28743cfcbb5d3))
- Replace AppPhase with optional GamePhase ([`7131fa1`](https://github.com/mateo-m/empo-app/commit/7131fa122dc669299f8002f310fa04b90fc11422))
- Add @MainActor to observable state classes ([`1abc066`](https://github.com/mateo-m/empo-app/commit/1abc0662b61a79448c85e5778830a3e06cceec3d))
- Decompose PlayerView into KeyCatalog, DebugOverlayView, and ControlsEditModifier ([`2bdebf0`](https://github.com/mateo-m/empo-app/commit/2bdebf0a40e49c77943db170480d5756ccdaac0b))
- Decompose GameLibraryView into ImportButton and GameContextMenu ([`c87d1b3`](https://github.com/mateo-m/empo-app/commit/c87d1b31c44345fb2b2dc8906390b14dc82e85ae))
- Remove dead AppState forwarding methods to EngineState ([`a47836b`](https://github.com/mateo-m/empo-app/commit/a47836b7396488bc38573ef95f28197873f2b124))
- Remove unnecessary comments and improve hasCustomizations scalability ([`4b6b94d`](https://github.com/mateo-m/empo-app/commit/4b6b94d2b4f9f68aff02b8b6cfbe35bcd114d998))
- Extract pause/resume into PauseManager, inline quit into PlayerView ([`7efb44d`](https://github.com/mateo-m/empo-app/commit/7efb44d235d5798abbc2d73c8a1004ba6084faaf))
- Use anchor-based positioning for import button expanded state ([`a1d66fc`](https://github.com/mateo-m/empo-app/commit/a1d66fc8343316c0f8b1b2d1794cfcaab70eeb87))
- Rename spacing tokens xxl/xxxl/xxxxl to _2xl/_3xl/_4xl ([`1204d94`](https://github.com/mateo-m/empo-app/commit/1204d94d4dcfb4805f68a28a389a3029c5d9b85d))
- Add IconButton component, migrate indicators, remove MARK comments ([`6f1debb`](https://github.com/mateo-m/empo-app/commit/6f1debb8126be04733c62fbc677fa42884c98aea))
- Split Primitives.swift, add Chip component, fix title edit dismiss ([`43150b4`](https://github.com/mateo-m/empo-app/commit/43150b42ea4993aa4e4ef9767a6f38b0e6c3f927))
- IconButton style variants, use in player toolbar, fix header tint ([`e311551`](https://github.com/mateo-m/empo-app/commit/e311551a7af05497df1b725204c76a18ce168b13))
- Game info view from List to ScrollView with full-bleed banner ([`1886faf`](https://github.com/mateo-m/empo-app/commit/1886faf4f29cbd6ea9481c70156830cce8f85db9))
- Codebase cleanup - deduplicate, remove unused code, fix circular deps, strengthen types ([`dd6614c`](https://github.com/mateo-m/empo-app/commit/dd6614ca455a7a70729703b39b2c63fe2fe403bb))
- Extract spinnerring + pausesnapshotoverlay, widen hero card in landscape ([`ce4f187`](https://github.com/mateo-m/empo-app/commit/ce4f187ae58b2ceb6a7c6f922a107678c75c70e4))
- Gamestatusindicator kind enum + stale crash marker detection ([`429c7f4`](https://github.com/mateo-m/empo-app/commit/429c7f4948d259d922f21e5777b9fff89e2b1c29))
- Assemble assets.bundle from engine submodule at build time ([`a0403fe`](https://github.com/mateo-m/empo-app/commit/a0403fe39e703e4bbb6189fd832631e436cdb365))
- Rename ios-prefixed files to platform-neutral ([`959f0ab`](https://github.com/mateo-m/empo-app/commit/959f0ab28f6d90e05db88e22e667f9d904149d3f))
- Splash panning uses continuous canvas phase, drop gamepad icon ([`780b08a`](https://github.com/mateo-m/empo-app/commit/780b08acf6e6f270aa515f9e60ac3a267a77ec1e))
- Rename ios_settings.json to game_settings.json and simplify save ([`23fbf54`](https://github.com/mateo-m/empo-app/commit/23fbf5449f5395e0411d0b6611578a12820faf21))
- Give ExperimentalSheetScaffold title/caption/message api ([`6d33df4`](https://github.com/mateo-m/empo-app/commit/6d33df47522a9297608ab36ec258b22a88f83c42))
- Collapse experimental sheets into native navigation pattern ([`73849f7`](https://github.com/mateo-m/empo-app/commit/73849f796fc7adc17297f3260adcc4cb357c77ac))
- Centralize UserDefaults keys, drop unshipped migrations (#11) ([`f01793f`](https://github.com/mateo-m/empo-app/commit/f01793f4bc9075ba31fcac58e308da3f75d2f7d0))
- Consolidate design tokens in theme (#12) ([`2afb532`](https://github.com/mateo-m/empo-app/commit/2afb532ff63db91317c267a9165a6ae1838909d6))
- Inject app services via swiftui environment (#13) ([`e07eb20`](https://github.com/mateo-m/empo-app/commit/e07eb208634ff9022b7f0bf69bb9d7348c5be364))
- Split appstate into crash, logging, termination helpers (#14) ([`33c8076`](https://github.com/mateo-m/empo-app/commit/33c8076b29c5303325a66ac625db15e6867501b3))
- Split playerview into geometry, toolbar, controls overlay (#15) ([`1882376`](https://github.com/mateo-m/empo-app/commit/188237649948e59ef524dd1c8e4946e133715950))
- Split gamelibraryview into hero card, search bar, sort sheet, sorting helpers (#16) ([`3155ae7`](https://github.com/mateo-m/empo-app/commit/3155ae7d86389df7cd3e5a64facdc250bc09a5e2))
- Remove dead code, add theme tokens, migrate literals (#17) ([`d7038df`](https://github.com/mateo-m/empo-app/commit/d7038df1a760ae4edc86d1969f3af072d21865b2))
- Migrate dispatchqueue hops to structured concurrency (#18) ([`5649b51`](https://github.com/mateo-m/empo-app/commit/5649b5129eeadf6480ea8762825c20146c880d72))
- Fill accessibility gaps and align debug overlay with theme tokens (#22) ([`43aebe9`](https://github.com/mateo-m/empo-app/commit/43aebe97d178f643a87e2078e30cc77f9cd8798b))
- Tidy up code comments (#23) ([`76b2299`](https://github.com/mateo-m/empo-app/commit/76b22992fceec11d807a150a6dcb6118b79e48de))
- Drop legacy config migration code (pre-launch, no users to migrate) ([`84d43aa`](https://github.com/mateo-m/empo-app/commit/84d43aabd4aae283192d8e500327f2d4007be90d))
- Drop dead per-game cheats toggle (was stored but never read at runtime) ([`2a9f1ba`](https://github.com/mateo-m/empo-app/commit/2a9f1ba4dd3cfe9a7af7acddd6f31a9ae55fc8dc))
- Co-locate per-game state under Games/<id>/ (#31) ([`9d7ed76`](https://github.com/mateo-m/empo-app/commit/9d7ed768f4ba51794ffbf804a157aacd07e844dd))
- Rename tip/tipstore to hint/hintstore (avoid app store reviewer iap ambiguity) ([`abccb81`](https://github.com/mateo-m/empo-app/commit/abccb8118e04725586269ed26312148b7a5b74f9))
- Drop mkxp.original.json snapshot; @setting wrappers; render-scale rework; vsync key fix ([`b60dc8a`](https://github.com/mateo-m/empo-app/commit/b60dc8a85205a0ffb031fa30df88e1d43c66d952))
- Consolidate per-session bridge resets via mkxp_resetsessionstate ([`a8b1967`](https://github.com/mateo-m/empo-app/commit/a8b1967c38e402232ef78da2cb7b4a4a7fb5b924))

### UI

- Show beta badge next to renderer label when angle selected ([`11c55b6`](https://github.com/mateo-m/empo-app/commit/11c55b637244e06818474abf0ded0cfdf616a02f))
- Add motion slow/gentle and radius.sheet tokens ([`2906ac1`](https://github.com/mateo-m/empo-app/commit/2906ac121841ba9ebcadb4c2ed4ca22f8fa6c57b))
- Accessibility, motion tokens, list press style, empty state polish ([`b7408b7`](https://github.com/mateo-m/empo-app/commit/b7408b7e49deba645918d5e88b3da1f2aa6abe06))
- Tip banner uses brand color and blur transition ([`4dc7de2`](https://github.com/mateo-m/empo-app/commit/4dc7de24b92530b3e21c95ba70caa2c1a4e64484))
- Brighten brand orange ([`86ec66c`](https://github.com/mateo-m/empo-app/commit/86ec66c790c3bfcd1b141e1fa315ab1a54fbeeff))
- Tip banner uses smaller semibold text ([`8f85c85`](https://github.com/mateo-m/empo-app/commit/8f85c85385e26f5ff83be85a6652434568830841))
- Add shadow to splash wordmark matching loading view ([`aaea4c1`](https://github.com/mateo-m/empo-app/commit/aaea4c1b4ac6fa84f7e7f1b2deedc6cfd9731107))
- Fix grid card placeholder ignoring color scheme; add gradient ([`fe109d5`](https://github.com/mateo-m/empo-app/commit/fe109d528a913586716bc85bd1352e121f828910))
- Remove gamepad icon and match splash wordmark in settings header ([`26012ae`](https://github.com/mateo-m/empo-app/commit/26012ae4aa00c2b48b01b9fcc93b3d6ced1a58ca))
