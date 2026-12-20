# Pacific Sci-Fi Archipelago — Reusable High-Poly 3D Asset Library (`assets/`)

Standardized glTF 2.0 (`.glb`) studio asset library designed for cross-project reuse across **Godot 4.x / Unreal Engine 5 / Unity / Blender**.

## Conventions
- **Coordinate System**: glTF 2.0 standard (`+Y` up, `-Z` forward, `+X` right).
- **Scale & Pivot**: Real-world meters (`1.0 unit = 1m`) for architecture, characters, vehicles, weapons & props; normalized unit height (`1.0m` tall, bottom-center pivot `(0,0,0)`) for scalable nature/arcology kits so instances scale cleanly without pivot drift.
- **Materials**: Embedded PBR metallic-roughness + OpenGL normal maps (Poly Haven CC0 concrete, aerospace titanium, maritime hull steel, ripstop woven fabric, bark, photogrammetry stone) — zero external texture path breakage when copied into another project.
- **LODs**: High-poly hero source meshes exported cleanly (`1K–17.8K tris`); GPU-instanced multi-kilometer forest/palm kits include explicit LOD1 companions (`*_lod.glb`, `~1.15K–1.27K tris`) for MultiMesh efficiency, while Godot 4.7 also auto-generates per-mesh distance LODs (`meshes/generate_lods = true`).

---

## 1. Characters (`assets/chars/`) — Rigged + Mixamo Skeletal Animations (`Idle`, `Walk`, `Run`, `TPose`)
| Asset | Description | Rig / Materials |
|---|---|---|
| `lingfeng_pro.glb` | **先驱 R-01** Expedition Exo-Operative (Ceramic-White / Carbon / International-Orange + beveled PBR skinned dorsal thruster-pack on `mixamorig:Spine2`) | 49-bone Mixamo skeleton + 4 clips + 1K weathered PBR |
| `muyu_pro.glb` | **先锋 S-02** Deep-Pelagic Recon Operative (Cobalt-Titanium / Obsidian / Solar-Gold + beveled PBR skinned dorsal pack) | 49-bone Mixamo skeleton + 4 clips + 1K weathered PBR |

## 2. Enemies (`assets/enemies/`) — Rigged Animated Mechs & Drones
| Asset | Description | Features |
|---|---|---|
| `mech_guard.glb` | Articulated Bipedal Patrol Mech (`BrainStem`, Khronos CC0) | Full skeletal mechanical walk animation |
| `drone_scout.glb` | Armored Hover Recon Drone (`DamagedHelmet`, Khronos CC0) | AAA PBR metallic/emissive weathered helmet drone |
| `boss_core.glb` | Heavy Orbital Core Boss (`PrimaryIonDrive`) | Multi-ring armored sci-fi titan core |

## 3. Sci-Fi Weapons (`assets/weapons/`) — 8 Sculpted Hard-Surface PBR Weapons (`2.3K–8.2K tris`)
All weapons use standardized material slots (`WepBody`, `WepCeramic`, `WepTrim`, `WepGrip`, `WepGlow`) for instant colorway/skin re-tinting in any engine.
| Asset | Tris | Role / Description |
|---|---:|---|
| `blade_plasma.glb` | 5,664 | High-frequency curved mono-molecular katana with plasma bevel & ribbed grip |
| `bow_composite.glb` | 8,196 | Split-limb carbon compound tactical energy bow with dual cams, stabilizer & nocked plasma arrow |
| `gauntlet_volt.glb` | 2,360 | Armored kinetic exo-gauntlet with articulated knuckle pistons & arc coils |
| `rifle_pulse.glb` | 6,048 | Bullpup sci-fi pulse carbine with Picatinny rail, holo optic, vented shroud & glowing battery mag |
| `scatter_cannon.glb` | 3,468 | Heavy twin-barrel thermal plasma scattergun with ribbed pump shroud |
| `lance_rail.glb` | 3,356 | Long-barrel twin-rail electromagnetic sniper lance with precision telescope |
| `orbit_disc.glb` | 6,172 | Multi-ring magnetic grav-chakram with 12 aerodynamic blades |
| `resonance_bell.glb` | 5,516 | Flared harmonic acoustic shield-resonator emitter with brass/titanium gimbal rings |

## 4. Vehicles & Flight Gear (`assets/vehicles/`, `assets/scifi/glider_pro.glb`)
| Asset | Tris | Description |
|---|---:|---|
| `vehicles/supercar.glb` | ~38K | Open-top supercar chassis (`BodyPaint`, `WheelFL/RL/FR/RR`, glass, trim) ready for dynamic repainting |
| `vehicles/vtol_wing_l.glb` | 5,312 | Left swept NACA-airfoil VTOL wing with 8-blade ducted turbofan nacelle & upturned winglet |
| `vehicles/vtol_wing_r.glb` | 5,312 | Right swept NACA-airfoil VTOL wing with 8-blade ducted turbofan nacelle & upturned winglet |
| `scifi/glider_pro.glb` | 2,560 | Double-surfaced ribbed ripstop-canvas & carbon-fiber expedition hang-glider with kingpost, tension wires & strobe pods |

## 5. Sci-Fi Megastructures & Coastal Infrastructure (`assets/scifi/`)
| Asset | Tris | Description |
|---|---:|---|
| `orbital_ring.glb` | 17,804 | 132m hovering Pacific Orbital Acoustic Ring-Station with 16 armored pods, cross-braced radial trusses & harmonic emitter |
| `mirror_spire.glb` | 10,144 | 276m bespoke coastal command mega-spire with 8 structural ribs, 3 sky-decks & comms needle |
| `research_gate.glb` | 5,776 | Brutalist concrete & steel Pacific acoustic monitoring gate with catwalk rails, dual radar dishes & solar telemetry |
| `arcology_a.glb` | 1,964 | Stepped coastal curtain-wall skyscraper with 3D vertical aluminum mullions, mullioned lobby storefronts & rooftop HVAC |
| `arcology_b.glb` | 2,684 | Octagonal coastal observatory skyscraper with external concrete shear fins & glowing crown halo |
| `arcology_c.glb` | 2,108 | Twin-winged cantilevered maritime research arcology with central elevated sky-bridge |
| `relay_turbine.glb` | 2,784 | Flanged tapered steel coastal wind-research mast & chamfered fiberglass nacelle |
| `turbine_rotor.glb` | 1,420 | 3-blade twisted NACA-airfoil fiberglass wind-turbine rotor with aerodynamic spinner & orange safety tips |
| `bridge_pylon.glb` | 1,528 | Sculpted 36m concrete & steel A-frame cable-stayed coastal viaduct portal tower |
| `checkpoint_gate.glb` | 2,568 | Racing holographic checkpoint portal with twin telemetry pylons |
| `streetlamp_pro.glb` | 604 | Curved architectural coastal LED streetlamp |
| `barrier.glb` | 420 | Poly Haven photogrammetry concrete jersey road barrier |
| `fort_ruin.glb` | 1,800 | Poly Haven photogrammetry weathered coastal stone bastion |

## 6. High-Poly Pacific Nature Photogrammetry (`assets/nature/`)
| Asset | Tris | Source / Description |
|---|---:|---|
| `coastal_cliff.glb` | 9,999 | Poly Haven `coastal_cliff_01` vertical sea-cliff face |
| `coastal_cliff_b.glb` | 9,999 | Poly Haven `coastal_cliff_02` wide volcanic coastal sea-cliff |
| `rock_face.glb` | 7,499 | Poly Haven `rock_face_01` stratified crag rock wall |
| `rock_face_b.glb` | 7,499 | Poly Haven `rock_face_02` weathered cliff bastion |
| `coast_rocks.glb` | 6,500 | Poly Haven `coast_rocks_01` shoreline volcanic rock cluster |
| `boulder.glb` / `rock_moss.glb` / `rock_crag.glb` | 4,500 / 4,499 / 4,500 | Poly Haven photogrammetry boulders & mossy outcrops |
| `island_tree.glb` / `island_tree_lod.glb` | 4,480 / 1,270 | Poly Haven `island_tree_01` gnarled coastal tree + GPU-instanced LOD1 |
| `island_tree_b.glb` / `island_tree_b_lod.glb` | 3,215 / 1,250 | Poly Haven `island_tree_02` rainforest jade coastal banyan + GPU-instanced LOD1 |
| `island_tree_c.glb` / `island_tree_c_lod.glb` | 3,216 / 1,250 | Poly Haven `island_tree_03` warm emerald coastal canopy + GPU-instanced LOD1 |
| `palm_tree.glb` / `palm_tree_lod.glb` | 4,792 / 1,149 | 32-ring leaning Pacific coconut palm (3D rachis ribs, 22 fronds, coconuts) + GPU-instanced LOD1 |
| `pine_tree.glb` / `snow_pine.glb` | 1,504 / 1,059 | Alpine coastal pine & heavily snow-blanketed spruce conifers (real Poly Haven pine bark PBR) |
| `maple_tree.glb` / `maple_tree_lod.glb` | 2,046 / 1,249 | Fiery Kyoto crimson-amber autumn maple + GPU-instanced LOD1 |
| `blossom_tree.glb` | 2,046 | Dreamy coastal shell-pink sakura/magnolia blossom tree |
| `dry_tree.glb` | 572 | Wind-twisted sun-bleached barren mountain juniper with botanical needle tufts |
| `snow_crag.glb` | 632 | Sculpted alpine basalt ridge flanked by faceted translucent glacial ice spires |
| `mesa_arch.glb` | 1,936 | Monumental stratified red-rock sandstone natural canyon arch with deep bedrock roots |
| `fern.glb` / `tropical_plant.glb` | 3,596 / 3,197 | Poly Haven `fern_02` & `calathea_orbifolia_01` tropical forest floor foliage |
| `shrub_a.glb` / `shrub_b.glb` | ~1,200 | Poly Haven coastal shrubs |

## 7. High-Poly Living Wildlife (`assets/wildlife/`)
| Asset | Tris | Description |
|---|---:|---|
| `stag_deer.glb` | 1,506 | Graceful spotted coastal Sika stag with royal branching antlers & pivoted `HeadNeck` for live grazing |
| `seabird_pro.glb` | 624 | Sculpted Pacific albatross with independently pivoted `WingL` & `WingR` for authentic wingbeat/gliding |
| `manta_ray.glb` | 1,929 | Sweeping cambered pelagic & sky manta ray with bioluminescent turquoise dorsal chevrons |
| `whale_sky.glb` | 2,044 | Majestic 22m Pacific humpback / astral tide-whale with pleated belly, sweeping pectoral fins & constellation lines |

## 8. High-Poly Props, Scenic Camps & Underwater Sanctuary (`assets/props/`)
| Asset | Tris | Description |
|---|---:|---|
| `camp_deck.glb` | 1,176 | Coastal timber & brushed-steel scenic overlook deck with brass telescope, campfire hearth, glowing lantern & deep hillside pilings |
| `recon_drone.glb` | 5,376 | Beveled titanium telemetry recon micro-drone with optical gimbal & ducted twin thruster booms |
| `beacon_core.glb` | 3,720 | Dual-ring astrolabe containment cage & faceted harmonic beacon crystal |
| `wind_crystal.glb` | 1,064 | Faceted energy crystal inside interlocking brass gyro-rings |
| `submerged_arch.glb` | 2,228 | Weathered concrete & glowing cyan-glyph sunken acoustic temple arch |
