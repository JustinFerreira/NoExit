# Model sizes (true exported size)

Every model now imports at scale 1 with no node scaling, so what you see in the game is exactly the size in the file (1 file unit = 1 game unit).
For reference, the player is 3.11 units tall (5'8", 1.73 m, at 1.8 units to a metre), eyes at 2.92. `Player_RealSize.tscn` is the same person in metres: 1.73 tall, eyes at 1.62.

"Was shown at" is how much the game used to shrink or enlarge the model to make it look right. That is roughly the factor the model is off by.
Rows with more than one value were placed at different sizes in different spots.

| Model | Exported size (units) | Was shown at | Was shown as (units) | Used in |
|---|---|---|---|---|
| Potted_Plant_1 | 2.801 x 4.827 x 2.816 | x1.0000 | 2.801 x 4.827 x 2.816 | Office, MainMenu |
| M_FireAlarm | 10.000 x 15.000 x 4.127 | x0.0200 | 0.200 x 0.300 x 0.083 | Office, ParkingGarage, OpeningCutscene, MainMenu |
| Papers_1 | 1.089 x 0.048 x 1.335 | x0.5000 | 0.544 x 0.024 x 0.667 | Office, MainMenu |
| Small_Bin | 32.796 x 51.672 x 44.688 | x0.0198 | 0.651 x 1.025 x 0.887 | Office, MainMenu |
| Model_Cubicle_Unwrapped | 2.364 x 2.000 x 2.299 | x1.2000 | 2.836 x 2.400 x 2.759 | Office, MainMenu |
| M_Chair_Unwrapped | 0.827 x 1.473 x 0.827 | x1.3176, x1.2000 | 0.992 x 2.028 x 1.138 / 0.992 x 1.768 x 0.992 | Office, MainMenu |
| M_Computer_Combined_Unwrapped | 0.868 x 0.681 x 0.839 | x1.2000 | 1.042 x 0.817 x 1.006 | Office, MainMenu |
| Tissue_Box | 16.658 x 17.661 x 28.023 | x0.0193 | 0.322 x 0.341 x 0.541 | Office, MainMenu |
| Folder_1 | 34.275 x 1.365 x 30.147 | x0.0183 | 0.626 x 0.025 x 0.551 | Office, MainMenu |
| Folder_2 | 64.898 x 1.782 x 36.152 | x0.0180 | 1.168 x 0.032 x 0.651 | Office, MainMenu |
| Sticky_Note | 11.816 x 0.545 x 12.059 | x0.0157, x0.0130, x0.1750 | 0.186 x 0.009 x 0.190 / 0.154 x 0.007 x 0.157 / 2.068 x 0.095 x 2.111 | Office, MainMenu, LevelDesigning |
| Mug_2 | 12.663 x 11.114 x 8.890 | x0.0192 | 0.243 x 0.213 x 0.171 | Office, MainMenu |
| Answering_Machine | 40.359 x 9.892 x 48.409 | x0.0143 | 0.579 x 0.142 x 0.694 | Office, MainMenu |
| Stapler | 5.336 x 10.130 x 29.071 | x0.0203, x0.0136, x0.0113 | 0.108 x 0.206 x 0.590 / 0.073 x 0.138 x 0.395 / 0.060 x 0.115 x 0.329 | Office, MainMenu, LevelDesigning |
| Sticky_Notes | 12.088 x 1.460 x 12.362 | x0.0154, x0.0156 | 0.186 x 0.022 x 0.190 / 0.189 x 0.023 x 0.193 | Office, MainMenu |
| Mug_1 | 11.320 x 9.490 x 8.193 | x0.0192, x0.0160 | 0.217 x 0.182 x 0.157 / 0.181 x 0.152 x 0.131 | Office, MainMenu, LevelDesigning |
| M_FireExtinguisher | 29.545 x 49.643 x 17.880 | x0.0200 | 0.591 x 0.993 x 0.358 | Office, ParkingGarage, OpeningCutscene, MainMenu |
| PictureFrame_3 | 13.012 x 13.366 x 9.229 | x0.0318, x0.0243 | 0.413 x 0.425 x 0.293 / 0.316 x 0.325 x 0.224 | Office, MainMenu |
| Pen_1 | 0.033 x 0.645 x 0.051 | x0.4800 | 0.016 x 0.310 x 0.025 | Office, MainMenu |
| Pencil | 0.028 x 0.725 x 0.028 | x0.4800, x0.5000 | 0.013 x 0.348 x 0.013 / 0.014 x 0.362 x 0.014 | Office, MainMenu |
| PictureFrame_1 | 14.496 x 20.259 x 13.538 | x0.0243, x0.0204 | 0.353 x 0.493 x 0.329 / 0.295 x 0.413 x 0.276 | Office, MainMenu |
| Pen_2 | 0.043 x 0.635 x 0.038 | x0.4800 | 0.021 x 0.305 x 0.018 | Office, MainMenu |
| PictureFrame_2 | 9.580 x 12.348 x 14.209 | x0.0243 | 0.233 x 0.300 x 0.346 | Office, MainMenu |
| PictureFrame_4 | 17.230 x 14.291 x 9.114 | x0.0244 | 0.421 x 0.349 x 0.223 | Office, MainMenu |
| M_CarKeys_Unwrapped | 13.026 x 2.549 x 10.534 | x0.0205, x0.0171 | 0.267 x 0.052 x 0.216 / 0.223 x 0.044 x 0.180 | Office, LevelDesigning |
| M_Box_Unwrapped | 42.138 x 29.188 x 35.150 | x0.0108, x0.0090 | 0.453 x 0.314 x 0.378 / 0.378 x 0.262 x 0.315 | Office, LevelDesigning |
| M_KillerPrimitive | 1.982 x 2.009 x 0.432 | x1.5507, x1.8255, x0.0194, x0.0374 | 3.074 x 3.115 x 0.670 / 3.619 x 3.667 x 0.789 / 0.039 x 0.039 x 0.008 / 0.074 x 0.075 x 0.016 | Office, ParkingGarage, OpeningCutscene, LevelDesigning |
| M_Elevator_Simple_Unwrapped | 2.278 x 2.486 x 2.229 | x1.8061 | 4.114 x 4.490 x 4.026 | Office, ParkingGarage |
| M_MopBucket_Unwrapped | 94.693 x 134.023 x 57.790 | x0.0162 | 1.532 x 2.168 x 0.935 | Office |
| M_Mop | 47.265 x 185.545 x 36.516 | x0.0130 | 0.616 x 2.417 x 0.476 | Office |
| M_GaragePole_Unwrapped | 0.141 x 1.384 x 0.141 | x1.4000 | 0.197 x 1.937 x 0.197 | ParkingGarage, OpeningCutscene |
| M_ParkingDrum_Simple | 0.872 x 1.320 x 0.872 | x1.7756 | 1.547 x 2.344 x 1.547 | ParkingGarage, OpeningCutscene |
| M_Rubbish_Unwrapped | 0.618 x 1.261 x 0.618 | x1.3111 | 0.810 x 1.653 x 0.810 | ParkingGarage, OpeningCutscene |
| M_ReflectiveSign_Unwrapped | 200.000 x 26.781 x 200.000 | x0.0060 | 1.200 x 0.161 x 1.200 | ParkingGarage, OpeningCutscene |
| M_Camera_Unwrapped | 11.792 x 24.466 x 44.503 | x0.0300 | 0.354 x 0.734 x 1.335 | ParkingGarage, OpeningCutscene |
| M_Fence | 403.383 x 84.890 x 11.998 | x0.0200 | 8.068 x 1.698 x 0.240 | ParkingGarage, OpeningCutscene |
| M_Recycling_Unwrapped | 0.618 x 1.261 x 0.618 | x1.2000 | 0.741 x 1.513 x 0.741 | ParkingGarage, OpeningCutscene |
| M_GarageLightFixture | 63.002 x 14.398 x 63.002 | x0.0200, x0.0004 | 1.260 x 0.288 x 1.260 / 0.025 x 0.006 x 0.025 | ParkingGarage, OpeningCutscene, LevelDesigning |
| M_GarageRailings | 753.754 x 250.000 x 3.251 | x0.0200 | 15.075 x 5.000 x 0.065 | ParkingGarage, OpeningCutscene |
| M_Sign_Unwrapped | 1.455 x 0.414 x 0.042 | x1.0000 | 1.455 x 0.414 x 0.042 | ParkingGarage, OpeningCutscene |
| M_GarageLevelSign_Unwrapped | 100.000 x 100.000 x 0.001 | x0.0100 | 1.000 x 1.000 x 0.000 | ParkingGarage, OpeningCutscene |
| M_DirectionalArrow | 93.157 x 0.001 x 298.162 | x0.0200 | 1.863 x 0.000 x 5.963 | ParkingGarage, OpeningCutscene |
| M_Pipe_BigLong | 0.116 x 0.116 x 4.403 | x1.5000 | 0.174 x 0.174 x 6.605 | ParkingGarage, OpeningCutscene |
| M_Pipe_BigConnection | 0.139 x 0.158 x 0.110 | x1.5000 | 0.209 x 0.237 x 0.165 | ParkingGarage, OpeningCutscene |
| M_Pipe_Junction | 0.176 x 0.231 x 0.423 | x1.5000 | 0.264 x 0.347 x 0.635 | ParkingGarage, OpeningCutscene |
| M_Pipe_Big90 | 0.383 x 0.176 x 0.417 | x1.5000 | 0.574 x 0.263 x 0.626 | ParkingGarage, OpeningCutscene |
| M_Pipe_BigMed | 0.116 x 0.116 x 2.202 | x1.5000, x1.3080, x1.4581, x1.5942, x1.0608, x1.1266 | 0.174 x 0.174 x 3.302 / 0.174 x 0.174 x 2.034 / 0.174 x 0.174 x 3.026 / 0.174 x 0.174 x 3.925 / 0.174 x 0.174 x 0.401 / 0.174 x 0.174 x 0.836 | ParkingGarage, OpeningCutscene |
| M_PipeHolster_Unwrapped | 0.335 x 0.591 x 0.177 | x1.5000 | 0.503 x 0.887 x 0.265 | ParkingGarage, OpeningCutscene |
| M_Pipe_Small90 | 0.255 x 0.117 x 0.278 | x1.5000 | 0.382 x 0.175 x 0.417 | ParkingGarage, OpeningCutscene |
| M_Pipe_BigOffset | 0.176 x 0.352 x 0.388 | x1.5000 | 0.264 x 0.529 x 0.582 | ParkingGarage, OpeningCutscene |
| M_Pipe_BigSharp90 | 0.362 x 0.116 x 0.367 | x1.5000 | 0.543 x 0.174 x 0.550 | ParkingGarage, OpeningCutscene |
| M_Pipe_SmallShort | 0.074 x 0.074 x 0.704 | x1.5000 | 0.111 x 0.111 x 1.056 | ParkingGarage, OpeningCutscene |
| M_Pipe_BigWide90 | 0.822 x 0.116 x 0.834 | x1.5000 | 1.234 x 0.174 x 1.252 | ParkingGarage, OpeningCutscene |
| M_Pipe_BigJunction | 0.229 x 0.171 x 0.476 | x1.5000 | 0.343 x 0.257 x 0.713 | ParkingGarage, OpeningCutscene |
| M_NPCar_Unwrapped | 202.505 x 115.720 x 493.625 | x0.0202 | 4.094 x 2.339 x 9.978 | ParkingGarage, OpeningCutscene |
| M_SpareTire_Unwrapped | 27.661 x 76.770 x 76.770 | x0.0202, x0.0194, x0.0374, x0.0008 | 0.559 x 1.552 x 1.552 / 0.538 x 1.492 x 1.492 / 1.033 x 2.868 x 2.868 / 0.022 x 0.062 x 0.062 | ParkingGarage, OpeningCutscene, LevelDesigning |
| M_RoofRail_Unwrapped | 104.138 x 12.802 x 157.879 | x0.0202, x0.0008 | 2.105 x 0.259 x 3.191 / 0.084 x 0.010 x 0.128 | ParkingGarage, OpeningCutscene, LevelDesigning |
| M_SUV_Unwrapped | 206.232 x 138.186 x 471.108 | x0.0200, x0.0008 | 4.125 x 2.764 x 9.422 / 0.167 x 0.112 x 0.381 | ParkingGarage, OpeningCutscene, LevelDesigning |
| M_Truck_Unwrapped | 525.680 x 142.329 x 223.623 | x0.0200 | 10.514 x 2.847 x 4.472 | ParkingGarage, OpeningCutscene |
| M_ParkBlock | 2.488 x 0.184 x 0.278 | x1.7038 | 4.240 x 0.313 x 0.474 | ParkingGarage, OpeningCutscene |
| M_HandicapSign | 112.363 x 0.000 x 112.363 | x0.0300 | 3.371 x 0.000 x 3.371 | ParkingGarage, OpeningCutscene |
| M_ParkingLine | 27.861 x 0.001 x 622.752 | x0.0150, x0.0140, x0.0119, x0.0116, x0.0112, x0.0108, x0.0115, x0.0143, x0.0131, x0.0128, x0.0104, x0.0099, x0.0123, x0.0137, x0.0145, x0.0130, x0.0132, x0.0152, x0.0114 | 0.418 x 0.000 x 9.341 / 0.418 x 0.000 x 7.533 / 0.418 x 0.000 x 3.490 / 0.418 x 0.000 x 3.071 / 0.392 x 0.000 x 2.835 / 0.388 x 0.000 x 2.073 / 0.436 x 0.000 x 2.444 / 0.409 x 0.000 x 8.234 / 0.369 x 0.000 x 6.880 / 0.418 x 0.000 x 5.162 / 0.365 x 0.000 x 1.859 / 0.352 x 0.000 x 1.271 / 0.418 x 0.000 x 4.220 / 0.418 x 0.000 x 6.838 / 0.418 x 0.000 x 8.492 / 0.418 x 0.000 x 5.555 / 0.418 x 0.000 x 6.004 / 0.418 x 0.000 x 9.801 / 0.418 x 0.000 x 2.619 | ParkingGarage, OpeningCutscene |
| M_Payphone | 38.302 x 176.927 x 37.904 | x0.0200 | 0.766 x 3.539 x 0.758 | ParkingGarage, OpeningCutscene |
| M_StopSign_Unwrapped | 81.189 x 212.435 x 7.533 | x0.0200 | 1.624 x 4.249 x 0.151 | ParkingGarage, OpeningCutscene |
| M_YieldSign_Unwrapped | 79.315 x 212.624 x 7.533 | x0.0200 | 1.586 x 4.252 x 0.151 | ParkingGarage, OpeningCutscene |
| M_TrafficCone_Unwrapped | 53.592 x 77.292 x 53.592 | x0.0200 | 1.072 x 1.546 x 1.072 | ParkingGarage, OpeningCutscene |
| M_CarBodyPlayer | 178.251 x 115.720 x 493.625 | x0.0194, x0.0374 | 3.464 x 2.249 x 9.594 / 6.659 x 4.323 x 18.442 | ParkingGarage, OpeningCutscene, LevelDesigning |
| M_CarDoorPlayer | 43.185 x 109.462 x 105.793 | x0.0194, x0.0374 | 0.839 x 2.127 x 2.056 / 1.613 x 4.089 x 3.952 | ParkingGarage, OpeningCutscene, LevelDesigning |
| M_CarHood | 138.497 x 18.417 x 101.855 | x0.0194, x0.0374 | 2.692 x 0.358 x 1.980 / 5.174 x 0.688 x 3.805 | ParkingGarage, OpeningCutscene, LevelDesigning |
| M_GasCap | 8.806 x 16.434 x 16.144 | x0.0194, x0.0374 | 0.171 x 0.319 x 0.314 / 0.329 x 0.614 x 0.603 | ParkingGarage, OpeningCutscene, LevelDesigning |
| M_Steering | 35.507 x 35.053 x 14.232 | x0.0194, x0.0374 | 0.690 x 0.681 x 0.277 / 1.327 x 1.310 x 0.532 | ParkingGarage, OpeningCutscene, LevelDesigning |
| M_CarHoodInterior | 138.497 x 42.273 x 102.614 | x0.0194, x0.0374 | 2.692 x 0.822 x 1.994 / 5.174 x 1.579 x 3.834 | ParkingGarage, OpeningCutscene, LevelDesigning |
| M_CarInterior2 | 29.334 x 108.962 x 105.679 | x0.0194, x0.0374 | 0.570 x 2.118 x 2.054 / 1.096 x 4.071 x 3.948 | ParkingGarage, OpeningCutscene, LevelDesigning |
| M_CarInterior3 | 175.600 x 115.398 x 193.666 | x0.0194, x0.0374 | 3.413 x 2.243 x 3.764 / 6.560 x 4.311 x 7.235 | ParkingGarage, OpeningCutscene, LevelDesigning |
| M_CarWindow | 160.746 x 42.139 x 260.922 | x0.0194, x0.0374 | 3.124 x 0.819 x 5.071 / 6.005 x 1.574 x 9.748 | ParkingGarage, OpeningCutscene, LevelDesigning |
| M_GasIntake | 7.022 x 16.113 x 16.083 | x0.0194, x0.0374 | 0.136 x 0.313 x 0.313 / 0.262 x 0.602 x 0.601 | ParkingGarage, OpeningCutscene, LevelDesigning |
| M_CarInterior1 | 172.283 x 105.397 x 220.336 | x0.0194, x0.0374 | 3.348 x 2.048 x 4.282 / 6.436 x 3.938 x 8.232 | ParkingGarage, OpeningCutscene, LevelDesigning |
| M_GasCanister_Alternate | 0.142 x 0.593 x 0.343 | x1.4546, x1.4461, x2.7961 | 0.206 x 0.862 x 0.499 / 0.205 x 0.857 x 0.496 / 0.396 x 1.658 x 0.959 | ParkingGarage, OpeningCutscene, LevelDesigning |
| M_Killer_LowUV | 531.403 x 436.022 x 78.936 | x0.0106, x0.0099, x0.0079 | 5.618 x 4.609 x 0.834 / 5.244 x 4.303 x 0.779 / 4.210 x 3.454 x 0.625 | ParkingGarage, OpeningCutscene |
| M_Battery_Unwrapped | 26.000 x 26.612 x 17.300 | x0.0383, x0.0244 | 0.996 x 1.020 x 0.663 / 0.634 x 0.649 x 0.422 | ParkingGarage |
| M_GasCanister_Compact | 0.142 x 0.457 x 0.343 | x2.6400 | 0.374 x 1.207 x 0.905 | ParkingGarage |
| M_Lamp | 28.770 x 51.446 x 47.912 | x0.0144 | 0.414 x 0.741 x 0.690 | MainMenu |

Characters (killer, NPCs, janitor body) and the elevator/bear-trap rigs: their Skeleton3D scale (about x0.01, from a cm FBX export) was also set to 1, so they now show at their exported size too.

## Level shells

The shells now import at scale 1 too. In the levels, the scale they need sits on the shell node instead, so you can see how far off each one is:

| Shell | Exported size (units) | Old import scale | Node scale in the spread (true-size) levels |
|---|---|---|---|
| OfficeMesh | 328.1 x 32.4 x 410.4 | x0.16 | x8 (its ceiling is 32 units, so it's roughly 10x too small for the cm props) |
| ParkingGarageMesh | 9959 long | x0.02 | x1 (already matches the cm props) |
| ramp | 471.6 x 145.3 x 752.3 | x0.2 | x10 |
| NewOfficeMesh | 7.0 x 0.85 x 3.6 | x10 | x500 |

## Review scenes (Loop Select menu, bottom row)

- **Fitted Office / Fitted Garage** (`Levels/Fitted/`): standalone copies of Office and ParkingGarage at the sizes that look right together, the same as the game looked before the true-size change.
- **Model Lineup** (`Levels/Review/ModelLineup.tscn`): every model and level shell at its exact exported size, side by side with labels, and a red 3.3-unit capsule (player height) next to each.
