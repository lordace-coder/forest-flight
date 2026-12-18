# Forest Flight

You hatch as a baby sparrow in a forest nest. Watch your mother leave the nest, search a clearing, and bring back worms. Forage on foot if she is taken by a predator. After three meals, fly through the practice rings and lose the hawk in the ferns. Find the riverbloom and accept its offer to unlock the kingfisher. At the riverside egg, pick a species for your next life. As a kingfisher, hunt two fish in the river to grow into an adult.

Open the Windows executable from the extracted game folder. On Android, sideload the APK from a GitHub Actions preview artifact or a signed GitHub release when available. To edit the game, import `project.godot` in Godot 4 and run the project with F5. The birds and world are built from 3D geometry in Godot.

## Field activities

After fledging, press **T** or tap **Time trial** to race through seven turquoise hoops in 60 seconds. Start a run from a different location to change the terrain. Tap the timer or press T to cancel. Your best time lasts for the session.

For wildlife spotting, keep an unfamiliar animal near the center of the camera within 38 metres for just over a second. Each new sighting restores some energy. Watch the wind reading on the left. Gusts drift your bird in flight and showers can reduce visibility.

## Nests and hunting

Land on a branch and tap **Choose nest tree** or press **N**. Use the same control near a trunk to collect a stick and back at your gold map marker to weave it in. Three deliveries make a nest. A bonded mate helps build and you need a bonded pair for eggs.

Bring extra sticks to slow raiders, leaves from other branches to conceal the nest, mud from dry banks to protect it from storms and feathers from the ground near birds or nest sites to warm eggs. Heavy rain can damage an unsealed nest. Repair it with a stick or mud. During a raid, fly within 10 metres and call or tap **Guard nest**.

Raptors have different diets. Eagles can skim for fish or strike hares, vipers, martens, smaller birds, kestrels and harriers. Start at least two metres above vipers and martens to avoid their counterattack. Raptors, jays, ravens and magpies can use **E** or the interaction prompt to steal a fresh catch or raid an unguarded nest. Nearby parents may repel you. Watch for groups of small birds driving predators away.

## Controls

| Control | Action |
| --- | --- |
| **A / D** or **Left / Right** | Turn |
| **W / S** or **Up / Down** | Move forward or brake |
| **Space** | Flap once. Hold for repeated wingbeats. |
| **Release Space** | Glide when you have enough altitude and airspeed. |
| **Shift** | Speed up. Gliding faster trades altitude for speed. |
| **X** | Dive. Kingfishers can dive into the river. |
| **E** | Interact. Call for food, pick up food, drink, inspect a blossom, hatch at a nest, or strike at a nearby fish. |
| **G / B / J** | Swallow / drop / feed with the food in your beak |
| **Tab** | Switch between watching Mother and the chick at the nest |
| **Right-mouse drag / C** | Pan the camera / return to flight follow |
| **V** | Switch between chase camera and first person |
| **Q** | Use your species ability. Sparrow and thrush quick-bank, kingfisher focuses on fish, and woodpecker grips a nearby branch. |
| **F** | Call to a nearby bird of your species |
| **M** | Open the map and view blossom markers |
| **F1** | Open the controls guide |
| **P** | Leave a dropping when digestion is ready |
| **R** | Restart |
| **Esc** | Pause and open control settings |

Android shows the touch controls automatically. Use the left stick to steer, hold the right-hand flight buttons, drag the open area to pan the camera, and tap the bottom prompt to interact. Tap the minimap to explore the larger map or the sparkle button to use your ability. On desktop, the touch controls are hidden by default. Pause and choose **Auto**, **Show**, or **Hide** to override the setting. The choice is saved on the device.

## Android export

Use the `Android` export preset with the matching Godot Android templates, OpenJDK 17, and the Android SDK configured in Godot. ETC2/ASTC VRAM texture import is enabled in the project. The release APK supports ARM64 and ARMv7 and uses package ID `com.lordace.forestflight`. Supply a release keystore via Godot’s signing settings or `GODOT_ANDROID_KEYSTORE_RELEASE_PATH`, `GODOT_ANDROID_KEYSTORE_RELEASE_USER`, and `GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD`. Keep the signing key private and reuse it for updates.

Run the game workflow manually in GitHub Actions for a preview artifact. The runner generates a temporary Android signing key for each preview. Android requires a matching signature to update an installed copy, so differently signed previews may need to be uninstalled first. The game’s local data can be removed by uninstalling it.

GitHub Actions builds public releases when a version tag is pushed. The version in `project.godot` and the Android preset must match the tag. A public Android release requires the repository’s encrypted `ANDROID_SIGNING_KEYSTORE_B64` and `ANDROID_SIGNING_PASSWORD` secrets for a persistent `forest-flight` key alias. The workflow tests the controls, validates the signed APK, and publishes it alongside the Windows ZIP and checksums.

## Flight and food

Energy is spent per flap and recovered after landing or catching a fish. Shift uses the same energy per flap as ordinary flight. The sparrow turns quickly, takes frequent low-cost wingbeats, and can start gliding lower. The kingfisher has stronger, less frequent wingbeats and a higher top speed, with wider turns and a lower flight ceiling. The camera follows your flight path unless you pan it.

Walk up to a worm or seed and press E to grab it. The kingfisher grabs fish with a successful strike. You can swallow, drop it for later, or feed a mate or chick. A meal produces a small dropping after digestion. After fledging, the Food meter turns orange when it is low. At zero you get an eight-second warning before starvation starts draining health. Swallow food to stop the damage. Release Space and hold S or the touch Brake button as you approach a branch or nest. Once you are close and slow enough, landing assist settles you onto the perch. At night, use E or the touch Interact prompt on a quiet perch to sleep and regain flight energy. Press E again or use the flight controls to wake.

## Nesting and generations

Choose the bird’s sex before hatching. An adult can use F to call for a mate of the same species. Land nearby and press E to court. As a male, share food with J to bond. As a female, wait for your mate to bring the first meal. Call again with F within 60 metres to request food after the 20-second cooldown. Keep your beak empty for delivery. A heart tracks your mate on both maps. If a predator takes your mate, you can court again and keep raising the brood. Choose a nest or perch branch and press E. A female player can lay eggs and stay at the nest to brood while her mate goes for food. A female mate gathers twigs, lays eggs, and broods after the player chooses a nest site.

Bring food to the nest and feed the chicks with J. Hungry chicks beg when a parent comes near. After two meals they take short practice flights. After three meals they forage and leave on their own once they have had time to practice in daylight. Return to their nest to choose a new generation, even after they leave. Mates keep to their own perch before nesting and forage nearby when their chicks need food. Select any unlocked species, including one you played before, and choose the hatchling’s sex. Each new generation needs two meals to grow before it can start a family.

Open the map with M or tap the minimap to see 17 evolution flowers. Tap a species label to pin its location or tap again to resume the mission. The kingfisher follows the introductory river quest. Other flowers can be collected as soon as you fledge. Pink diamonds show flowers you can unlock, and rings show flowers you have already unlocked. Inspect a flower with E and accept its offer to unlock its species for future generations.

The goshawk, owl, falcon, eagle, kestrel and harrier can hunt birds and hares. Approach the marked prey, press E or tap the strike prompt when in range, then swallow with G or feed your family with J. Q adds reach and activates your hunting ability. Owls can approach silently, kestrels hover, falcons dive, eagles climb, and goshawks and harriers accelerate into a turn.

## Water and exploration

Press E to drink while moving slowly at a pond edge or riverbank. The river carries birds downstream. Ponds have still water. If a sparrow gets soaked, steer and paddle to the bank, then wait for its wings to dry before taking off. The kingfisher is better suited to diving. A few deep river pools have predators that occasionally hunt near the surface.

Each region is 1.28 km across. After hatching at the riverside egg, open the map (M or touch), choose east or west and fly across that border above the trees. Sparrow Valley, Eagle Peaks and Golden Plains have separate rivers, roosts and local wildlife. Your mate travels with you. Returning during the same session restores local residents, nests and food timers. Closing the game clears this regional history.

On a rush warning, bank or dive across the attack line, or climb to avoid a ground hunter. Predators commit to their aim and need time to recover after a miss.

The game streams detailed ground, foliage, and perches near the player and uses simpler terrain in the distance. The green-and-gold HUD also works with a mouse or touch and has a live compass and minimap.

## Terrain and sky

Open `valley.tscn` in Godot to sculpt the Terrain3D landscape. Keep the region files in `valley/` with the scene. Flight, tree placement and ground food sample those heights directly. The river and ponds use separate beds, so check bank alignment after sculpting near water.

Sky3D follows the game clock and weather. Its night sky includes an adapted [Milky Way panorama by ESO/S. Brunier](https://www.eso.org/public/images/eso0932a/) under [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/).

## Wildwood wildlife

Birch Glens, Pine Ridges, Oldwood Groves, and Willow Banks have different trees and wildlife. Look for scattered birds adding sticks to nests, foraging for seeds and insects, diving for fish, and feeding their broods. Birds respond to calls nearby. You can also pick up food in the wild or hunt fish beyond the starter river.

Goshawks lead flying prey during the day. Owls hunt at night while other birds roost. Foxes and martens stalk low birds and hares along dry ground. Hares scatter when you approach. Vipers ambush birds on the ground. Look for seed, berry and worm patches throughout the valley and fish in ponds and along the river. Birds take cover and hunters search briefly when they lose sight of prey. Watch for the proximity alert and use cover or put distance between you and the predator. Predators hunt wild birds as well as the player. A hit takes health and energy. Rest on a safe perch with enough food and water to recover health. A fatal hit drops carried food and returns you to your current species’ nest with your story progress and unlocks intact.
