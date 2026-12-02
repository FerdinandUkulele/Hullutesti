# Asset provenance

Everything in `assets/` was recovered from the 2019 Windows build of *Big Bayou Boat*
(Unity 2019.1.3). The build doesn't record who made each file, so this list separates
what is clearly the team's own work from what **should be checked** before the game is
released publicly.

## Left out on purpose (Unity Standard Assets)

Unity's Standard Assets license only covers use inside Unity, so these were **not** carried over:

* First-person controller and its sounds (`Footstep01/02`, `Jump`, `Land`)
* Standard Assets water shaders/textures (replaced by `shaders/water.gdshader`)
* Default UI skin textures, the Standard Assets pause menu and `MouseOrbitImproved`

## Very likely the team's own work

Named in Finnish or made specifically for this game:

* Harbor (*Satama*), docks (*Laituri*), market stalls (*MyyntiKoju*), storehouse (*Varasto*),
  houses (*Talo*), fishing house, distillery, fort walls/gate/towers
* Riverboat, dock winch, treasure chest (*arkku*), crates (*Boxi*, *Box1*), barrels
* The `valtteri_*` models (life ring, trees, stump), plus chair, fence, fishing rod, axe and bricks
* Terrain sculpting and terrain texture painting
* Menu art: `NewGame.png`, `Quit.png`; instruction screens (`docs/original-unity-scripts/Ohje*.png`)
* Music: `Iloinen_musiikki` ("happy music")

## Please check before publishing

These look like they could come from asset-store or free packs:

| Asset | Why it's worth checking |
|---|---|
| `PineTreeWithLods_1` (all trees) | LOD-prepared pine tree, typical of a tree pack |
| `Rock1`–`Rock4`, `RockFlat*` | generic `default` mesh names from an imported pack |
| `Lightpost` (has a metalness map) | PBR texture set, typical of store assets |
| `DeadTree`, `Tree2Fbx`, `Tent`, `Campfire` | generic names |
| Sounds: `BoatLoop`, `CampfireLoop1`, `CastleSpirits`, `DistillerFireLoop`, `HarborAmbience`, `NatureAmbience`, `TreasureFound`, `VolcanoLoop`, `WaterFallLoop` | ambience loops are often from Freesound (CC licenses may need attribution) |
| Terrain layer textures (`Ground`, `Rock`, `Path Darker`, `Puro`, `GrassTexture2`) | common terrain texture names |

If something turns out to be third-party, either add the required credit here or
replace it. Its name is the same in `assets/` and in the original Unity project.
