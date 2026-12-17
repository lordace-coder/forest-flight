# Forest Flight

You hatch as a baby sparrow in a forest nest. Watch your mother leave the nest, search a clearing, and bring back worms. Forage on foot if she is taken by a predator. After three meals, fly through the practice rings and lose the hawk in the ferns. The riverbloom opens a second life as a kingfisher chick. Hunt two fish in the river to grow into an adult.

Open `Forest Flight - Wildwood.exe` to play on Windows. The Android release provides a signed APK for sideloading. To edit the game, import `project.godot` in Godot 4 and run the project with F5. The birds and world are built from 3D geometry in Godot.

## Controls

| Control | Action |
| --- | --- |
| **A / D** or **Left / Right** | Turn |
| **W / S** or **Up / Down** | Move forward or brake |
| **Space** | Flap once. Hold for repeated wingbeats. |
| **Release Space** | Glide when you have enough altitude and airspeed. |
| **Shift** | Speed up. Gliding faster trades altitude for speed. |
| **X** | Dive. Kingfishers can dive into the river. |
| **E** | Call for food, pick up food, drink, hatch at a nest, or strike at a nearby fish |
| **G / B / J** | Swallow / drop / feed with the food in your beak |
| **Tab** | Switch between watching Mother and the chick at the nest |
| **Right-mouse drag / C** | Pan the camera / return to flight follow |
| **V** | Switch between chase camera and first person |
| **Q** | Sparrow quick bank or kingfisher fish focus |
| **F** | Call to a nearby bird of your species |
| **R** | Restart |
| **Esc** | Pause and open control settings |

Android shows the touch controls automatically. Use the left stick to steer, hold the right-hand flight buttons, drag the open area to pan the camera, and tap the bottom prompt to interact. On desktop, the touch controls are hidden by default. Pause and choose **Auto**, **Show**, or **Hide** to override the setting. The choice is saved on the device.

## Android export

Use the `Android` export preset with the matching Godot Android templates, OpenJDK 17, and the Android SDK configured in Godot. ETC2/ASTC VRAM texture import is enabled in the project. The release APK supports ARM64 and ARMv7 and uses package ID `com.lordace.forestflight`. Supply a release keystore via Godot’s signing settings or `GODOT_ANDROID_KEYSTORE_RELEASE_PATH`, `GODOT_ANDROID_KEYSTORE_RELEASE_USER`, and `GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD`. Keep the signing key private and reuse it for updates.

GitHub Actions builds releases when a version tag is pushed. The version in `project.godot` and the Android preset must match the tag. Configure the repository’s encrypted `ANDROID_SIGNING_KEYSTORE_B64` and `ANDROID_SIGNING_PASSWORD` secrets for the `forest-flight` key alias. The workflow tests the controls, validates the signed APK, and publishes it alongside the Windows ZIP and checksums.

Energy is spent per flap and recovered after landing or catching a fish. Shift uses the same energy per flap as ordinary flight. The sparrow turns quickly, takes frequent low-cost wingbeats, and can start gliding lower. The kingfisher has stronger, less frequent wingbeats and a higher top speed, with wider turns and a lower flight ceiling. The camera follows your flight path unless you pan it.

Walk up to a worm or seed as a sparrow and press E to grab it. The kingfisher grabs fish with a successful strike. You can swallow, drop it for later, or feed a mate or chick. Brake with S to approach a branch, then descend onto it with X and release the controls. You can rest and regain flight energy there.

Choose the bird’s sex before hatching. An adult can use F to attract an eligible bird of the same species. Land nearby and press E to court. Share food with J to grow the pair bond, then press E at a nest or on a branch to make a nest together and lay eggs. Once the eggs hatch, carry food to the chicks and feed them with J.

## Water and exploration

Press E to drink while moving slowly at a pond edge or riverbank. The river carries birds downstream. Ponds have still water. If a sparrow gets soaked, steer and paddle to the bank, then wait for its wings to dry before taking off. The kingfisher is better suited to diving. A few deep river pools have predators that occasionally hunt near the surface.

The starter route stays in the same place. Beyond it, seeded terrain and trees fill a valley about 1.9 km across. The game streams detailed ground, foliage, and perches near the player and uses simpler terrain in the distance. The green-and-gold HUD also works with a mouse or touch and has a live compass and minimap.

## Wildwood wildlife

Birch Glens, Pine Ridges, Oldwood Groves, and Willow Banks have different trees and wildlife. Look for scattered birds adding sticks to nests, foraging for seeds and insects, diving for fish, and feeding their broods. Birds respond to calls nearby. You can also pick up food in the wild or hunt fish beyond the starter river.

Goshawks and owls pursue birds in flight. Foxes and martens stalk prey on the ground. Predators can hunt wild birds as well as the player. A hit takes health and energy. Rest on a safe perch with enough food and water to recover health. A fatal hit drops carried food and returns you to your current species’ nest with your story progress and unlocks intact.
