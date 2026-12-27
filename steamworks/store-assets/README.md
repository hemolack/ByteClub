# Byte Club Steam artwork

Open [Artwork.jpg](Review/Artwork.jpg) for the capsule designs, a thumbnail test and the suggested Library layout. [Screenshots.jpg](Review/Screenshots.jpg) shows the ten gameplay images in upload order.

Extract **Byte-Club-Steam-Store-Assets.zip** and use the four folders below to populate Steamworks. The review sheets and Godot scripts stay outside the ZIP.

| Folder | Steamworks slot | Size in pixels |
| --- | --- | --- |
| Store | Main capsule | 1232 × 706 |
| Store | Header capsule | 920 × 430 |
| Store | Small capsule | 462 × 174 |
| Store | Vertical capsule | 748 × 896 |
| Store | Page background | 1438 × 810 |
| Screenshots | Ten gameplay captures | 2560 × 1440 |
| Library | Capsule | 600 × 900 |
| Library | Header capsule | 920 × 430 |
| Library | Hero | 3840 × 1240 |
| Library | Logo, transparent PNG | 1280 × 720 |
| Icons | Community app icon, JPEG | 184 × 184 |
| Icons | Shortcut icon, transparent PNG | 256 × 256 |

Use the Store header for the storefront and the closer angle in Library for the client. Upload the Library hero and logo separately. Try a bottom-left logo at about 21% of the hero width to keep the collision visible.

## Render sources

The capsule compositions use the game's Rivet and Gyro models in custom paint, the workshop environment, a custom Byte Club wordmark and illustrated impact effects. Both icons use the project's BC emblem. The screenshots come from the game running seeded fights and sample builds. Some action shots hide the HUD. The 16:9 framing trims the bottom of the 16:10 canvas.

Run these commands separately from the repository root using a graphical GodotSteam 4.6.1 executable on your path as godot. The scripts replace the corresponding images and review sheets. Refresh the ZIP after rendering.

```powershell
godot --resolution 900x600 --audio-driver Dummy --script steamworks/store-assets/Source/art.gd
godot --resolution 2560x1600 --audio-driver Dummy --script steamworks/store-assets/Source/screens.gd
Push-Location steamworks/store-assets
Compress-Archive -Path Store,Library,Icons,Screenshots -DestinationPath Byte-Club-Steam-Store-Assets.zip -Force
Pop-Location
```

See the [Steamworks graphical asset guide](https://partner.steamgames.com/doc/store/assets), [store artwork requirements](https://partner.steamgames.com/doc/store/assets/standard) and [Library artwork requirements](https://partner.steamgames.com/doc/store/assets/libraryassets).
