extends SceneTree
## Pictures of map 3, the park (gray box, 2026-12-08): a top-down view of the whole map and views from the sky and
## from head height, for showing Tavish the layout. No player view, no AI.
##   xvfb-run -a godot --rendering-driver opengl3 -s tools/park_view.gd -- out=/tmp/park [only=top,gate,...]
##   atlas=<png>: draw with that park atlas instead (option pictures)
##   ad-hoc views in world metres: [shots=name,ex,ey,ez,ax,ay,az[,fov];name2,...] (only those are taken)
## Views: top (whole map, north up), then the named ones in VIEWS.

## name -> [camera position (layout metres u, height, v), look-at point (u, height, v), field of view]
const VIEWS := {
	# park round 2 (interiors), agent G: theater, midway, backlot, splash, east, north
	"g_theater_hall": [Vector3(181, 2.6, 241.6), Vector3(181, 1.4, 231), 85.0],
	"g_theater_stage": [Vector3(176, 2.9, 234.5), Vector3(186, 1.5, 231), 85.0],
	"g_theater_back": [Vector3(181, 1.7, 229.5), Vector3(172, 0.8, 227), 85.0],
	"g_theater_dress": [Vector3(169.4, 1.7, 241.5), Vector3(167, 0.9, 232), 80.0],
	"g_theater_light": [Vector3(190.6, 1.7, 241.5), Vector3(193, 0.9, 232), 80.0],
	"g_theater_lobby": [Vector3(168, 1.7, 246.5), Vector3(192, 0.9, 244), 80.0],
	"g_prize_shop": [Vector3(262, 1.7, 204.3), Vector3(268, 0.9, 195), 85.0],
	"g_booth": [Vector3(202, 1.7, 279.5), Vector3(202, 1.0, 272), 80.0],
	"g_ctrl_desks": [Vector3(266, 1.7, 45.3), Vector3(280, 0.9, 39), 85.0],
	"g_ctrl_power": [Vector3(263.3, 1.7, 45.3), Vector3(254, 0.7, 40), 85.0],
	"g_ctrl_bunks": [Vector3(257, 1.7, 50.8), Vector3(255, 0.5, 58), 85.0],
	"g_ctrl_break": [Vector3(265, 1.7, 50.8), Vector3(265, 0.7, 60), 85.0],
	"g_ctrl_lockers": [Vector3(273, 1.7, 50.8), Vector3(272, 0.7, 60), 85.0],
	"g_ctrl_security": [Vector3(281, 1.7, 50.8), Vector3(278, 0.7, 60), 85.0],
	"g_warehouse": [Vector3(300, 2.2, 61), Vector3(316, 1.5, 40), 85.0],
	"g_workshop": [Vector3(264, 2.2, 73.5), Vector3(262, 0.8, 100), 85.0],
	"g_offices_b": [Vector3(299, 1.7, 83.3), Vector3(299, 0.8, 75), 85.0],
	"g_offices_recep": [Vector3(292, 1.7, 99.3), Vector3(289, 0.8, 89), 85.0],
	"g_offices_break": [Vector3(301, 1.7, 88.8), Vector3(301, 0.8, 99), 85.0],
	"g_offices_lockers": [Vector3(309, 1.7, 88.8), Vector3(309, 0.8, 99), 85.0],
	"g_offices_up_d": [Vector3(319, 5.7, 83.3), Vector3(321, 4.6, 76), 85.0],
	"g_offices_up_f": [Vector3(309, 5.7, 88.8), Vector3(309, 4.6, 99), 85.0],
	"g_first_aid": [Vector3(267.5, 1.7, 293.5), Vector3(282, 0.8, 299), 85.0],
	"g_changing": [Vector3(300, 1.7, 286.8), Vector3(300, 0.7, 297), 85.0],
	"g_gallery": [Vector3(297.5, 1.7, 133.5), Vector3(306, 1.2, 145), 85.0],
	"g_wheel_hut": [Vector3(287, 1.7, 186.0), Vector3(302, 0.8, 189), 85.0],
	"g_station": [Vector3(99.5, 1.7, 134.5), Vector3(112, 1.0, 128), 85.0],
	"g_station_deck": [Vector3(112, 6.2, 135), Vector3(103, 4.8, 142), 85.0],
	"w_count_door": [Vector3(159.5, -6.3, 102.6), Vector3(168, -6.8, 104.2), 75.0],
	"w_count": [Vector3(168.9, -6.3, 104.2), Vector3(176, -7.3, 103.6), 90.0],
	"w_count_back": [Vector3(175.3, -6.3, 100.9), Vector3(169, -7.2, 107), 90.0],
	# park round 2 (interiors), agent F: the hotel
	"f_hotel_room": [Vector3(13.4, 5.7, 113.3), Vector3(6, 4.6, 109), 75.0],
	"f_hotel_room_e": [Vector3(18.6, 9.2, 108.8), Vector3(25, 8.2, 112), 75.0],
	"f_hotel_lobby": [Vector3(16, 1.7, 192.5), Vector3(9, 0.8, 182), 75.0],
	"f_hotel_desk": [Vector3(16, 1.7, 176), Vector3(17, 0.9, 166), 70.0],
	"f_hotel_diner": [Vector3(19.5, 1.7, 196), Vector3(23, 0.8, 236), 70.0],
	"f_hotel_kitchen": [Vector3(12.5, 1.7, 196), Vector3(6, 0.8, 226), 70.0],
	"f_hotel_kitchen_s": [Vector3(12, 1.7, 244), Vector3(5, 0.8, 256), 70.0],
	"f_hotel_office": [Vector3(19, 1.7, 117), Vector3(25, 0.8, 106), 75.0],
	"f_hotel_manager": [Vector3(13, 1.7, 103), Vector3(6, 0.9, 93), 75.0],
	"f_hotel_gift": [Vector3(13, 1.7, 105.5), Vector3(6, 0.9, 122), 75.0],
	"f_hotel_lounge": [Vector3(13, 1.7, 128.5), Vector3(6, 0.9, 150), 75.0],
	"f_gift_shop": [Vector3(165, 1.7, 300.8), Vector3(168, 0.8, 309), 80.0],
	"f_ticket_office": [Vector3(199, 1.7, 300.8), Vector3(202, 0.8, 308), 80.0],
	"f_ticket_booth": [Vector3(149, 1.7, 312.8), Vector3(149, 0.8, 318.5), 85.0],
	"f_saloon": [Vector3(135, 1.7, 259), Vector3(146, 1.0, 255), 80.0],
	"f_saloon_tables": [Vector3(143, 1.7, 253.2), Vector3(145, 0.8, 263), 80.0],
	"f_sheriff": [Vector3(111, 1.7, 254), Vector3(101, 1.0, 252), 80.0],
	"f_arcade": [Vector3(89, 1.7, 238.8), Vector3(92, 1.0, 246), 80.0],
	"f_photo": [Vector3(149, 1.7, 229.3), Vector3(149, 1.0, 219), 80.0],
	"f_candy": [Vector3(151.6, 1.7, 245), Vector3(163, 0.8, 246), 80.0],
	"f_food_court": [Vector3(164, 1.7, 205.4), Vector3(166, 0.8, 197), 85.0],
	"f_stall": [Vector3(136, 1.7, 115.3), Vector3(136, 0.8, 110.5), 90.0],
	"f_kiddie_hut": [Vector3(150, 1.7, 157.4), Vector3(150, 0.8, 152.5), 90.0],
	"f_tunnel": [Vector3(148, -2.3, 84), Vector3(148.5, -3.5, 92), 80.0],
	"f_haunted_foyer": [Vector3(75.3, 1.7, 233.5), Vector3(68, 1.0, 230), 85.0],
	"f_haunted_study": [Vector3(67, 1.7, 213), Vector3(74, 1.0, 208), 85.0],
	"f_haunted_hall": [Vector3(55, 1.7, 223), Vector3(42, 0.8, 212), 80.0],
	"f_haunted_dining": [Vector3(65.3, 1.7, 220), Vector3(60, 0.8, 210), 85.0],
	"f_haunted_bedroom": [Vector3(45.3, 1.7, 235), Vector3(40, 0.8, 227), 85.0],
	"f_haunted_crypt": [Vector3(45, 1.7, 237), Vector3(38, 0.5, 244), 85.0],
	"f_pit_hut": [Vector3(66, 1.7, 182.6), Vector3(66, 0.8, 178.5), 90.0],
	"f_golf_hut": [Vector3(44.6, 1.7, 287.5), Vector3(38, 0.8, 287.5), 90.0],
	# agent F: the shops' and kiosks' fronts (what each sells, in its windows and hatches)
	"f_shop_window": [Vector3(178.5, 1.7, 152.5), Vector3(174, 1.3, 152.5), 70.0],
	"f_shop_window_b": [Vector3(181.5, 1.7, 154), Vector3(186, 1.3, 154), 70.0],
	"f_kiosk_food": [Vector3(193.8, 1.6, 178.6), Vector3(193.3, 1.2, 182.1), 70.0],
	"f_shop_west": [Vector3(124.8, 1.7, 266.9), Vector3(120.5, 1.4, 272.5), 70.0],
	# art step 2, agent C (rides): head-height and close views of the set-pieces
	"c_wheel": [Vector3(220, 1.7, 200), Vector3(268, 18, 168), 60.0],
	"c_wheel_gondola": [Vector3(262, 2.3, 178), Vector3(266, 3, 168), 70.0],
	"c_wheel_hub": [Vector3(292, 25.7, 157), Vector3(268, 20, 168), 50.0],
	"c_wheel_hut": [Vector3(290, 1.7, 174), Vector3(290, 2.5, 184), 70.0],
	"c_coaster": [Vector3(176, 1.7, 112), Vector3(120, 9, 92), 70.0],
	"c_coaster_lift": [Vector3(70, 1.7, 100), Vector3(56, 14, 70), 70.0],
	"c_coaster_track": [Vector3(110, 6.3, 140), Vector3(90, 4, 128), 70.0],
	"c_coaster_far": [Vector3(150, 1.7, 30), Vector3(110, 8, 60), 70.0],
	"c_carousel": [Vector3(180, 1.7, 197), Vector3(180, 4, 180), 70.0],
	"c_carousel_in": [Vector3(184.5, 2.05, 185.5), Vector3(178, 1.8, 176), 70.0],
	"c_horse": [Vector3(182.2, 1.9, 186.6), Vector3(180, 1.3, 184.6), 60.0],
	"c_swings": [Vector3(206, 1.7, 164), Vector3(214, 6, 150), 70.0],
	"c_teacups": [Vector3(126, 1.7, 172), Vector3(132, 0.8, 162), 70.0],
	"c_kiddie": [Vector3(148, 1.7, 178), Vector3(144, 1, 168.8), 70.0],
	"c_drop": [Vector3(180, 1.7, 128), Vector3(180, 22, 82), 70.0],
	"c_drop_base": [Vector3(165, 1.7, 94), Vector3(176, 3, 77), 70.0],
	"c_drop_deck": [Vector3(186, 43.7, 91), Vector3(176, 45, 73), 70.0],
	"c_para": [Vector3(150, 1.7, 113), Vector3(140, 4.5, 104), 70.0],
	"c_para_close": [Vector3(136, 1.7, 108.5), Vector3(141, 4.2, 104), 70.0],
	"c_spinner": [Vector3(100, 1.7, 80), Vector3(110, 2.5, 72), 70.0],
	"c_spinner_close": [Vector3(105, 1.7, 76), Vector3(110, 1.8, 72), 70.0],
	"c_arena": [Vector3(224.5, 1.7, 120.5), Vector3(250, 1.5, 120.5), 70.0],
	"c_arena_stands": [Vector3(240, 1.7, 120.5), Vector3(240, 2.5, 110), 70.0],
	"c_arena_ramp": [Vector3(226, 1.7, 125), Vector3(229.5, 0.6, 120.5), 70.0],
	"c_arena_wreck": [Vector3(249.5, 1.7, 119.5), Vector3(244, 0.6, 116.5), 70.0],
	"c_wheel2": [Vector3(262, 2.3, 180), Vector3(268, 18, 168), 75.0],
	"c_drop_carriage": [Vector3(188, 22.7, 79), Vector3(183, 29.5, 88), 70.0],
	# (art step 2, agent D): shops, kiosks, carts, booths and D's set-pieces
	"d_shop_a": [Vector3(222.3, 1.7, 277.7), Vector3(219.0, 2.6, 272.7), 70.0],
	"d_shop_b": [Vector3(229.7, 1.7, 152.9), Vector3(226.6, 2.6, 147.7), 70.0],
	"d_shop_c": [Vector3(49.0, 1.7, 132.9), Vector3(53.6, 2.6, 136.7), 70.0],
	"d_shop_west": [Vector3(125.7, 1.7, 265.7), Vector3(122.1, 2.6, 270.5), 70.0],
	"d_kiosk_a": [Vector3(217.3, 1.7, 190.0), Vector3(214.5, 2.2, 195.3), 70.0],
	"d_kiosk_b": [Vector3(240.9, 1.7, 251.8), Vector3(246.7, 2.2, 253.2), 70.0],
	"d_kiosk_gate": [Vector3(155.0, 1.7, 318.5), Vector3(150.0, 1.8, 323.5), 70.0],
	"d_gate_arch": [Vector3(180.0, 1.7, 336.0), Vector3(180.0, 6.0, 310.0), 70.0],
	"d_gate_clock": [Vector3(178.0, 1.7, 322.0), Vector3(190.0, 15.0, 304.0), 70.0],
	"d_gate_booth": [Vector3(157.0, 1.7, 329.0), Vector3(149.0, 2.4, 315.5), 70.0],
	"d_gate_top": [Vector3(184.0, 17.6, 314.0), Vector3(190.0, 22.0, 305.0), 70.0],
	"d_gate_in": [Vector3(180.0, 1.7, 296.0), Vector3(180.0, 4.0, 312.0), 70.0],
	"d_hotel_front": [Vector3(30.0, 1.7, 298.0), Vector3(15.0, 8.0, 260.0), 70.0],
	"d_hotel_east": [Vector3(33.0, 1.7, 160.0), Vector3(26.0, 6.0, 180.0), 70.0],
	"d_hotel_pool": [Vector3(26.0, 1.7, 292.0), Vector3(14.0, 1.0, 276.0), 70.0],
	"d_hotel_far": [Vector3(70.0, 12.0, 300.0), Vector3(15.0, 8.0, 200.0), 60.0],
	"d_hotel_sign": [Vector3(60.0, 14.0, 175.0), Vector3(26.0, 18.0, 175.0), 60.0],
	"d_hotel_balc": [Vector3(29.0, 6.5, 205.0), Vector3(26.0, 8.0, 215.0), 70.0],
	"d_pool_rim": [Vector3(14.0, 1.4, 279.0), Vector3(17.0, 0.2, 285.0), 70.0],
	"d_mid_booth": [Vector3(204.0, 1.7, 283.0), Vector3(200.0, 2.0, 271.0), 70.0],
	"d_mid_booth_in": [Vector3(194.0, 1.7, 274.0), Vector3(204.0, 2.0, 271.5), 75.0],
	"d_mid_bumper": [Vector3(219.0, 1.7, 206.0), Vector3(217.0, 2.0, 222.0), 75.0],
	"d_mid_bumper_in": [Vector3(225.0, 1.8, 224.0), Vector3(214.0, 1.5, 218.0), 75.0],
	"d_mid_food": [Vector3(196.0, 1.7, 186.0), Vector3(196.0, 3.0, 196.0), 70.0],
	"d_mid_theater": [Vector3(181.0, 1.7, 214.0), Vector3(181.0, 4.0, 226.0), 70.0],
	"d_fr_saloon": [Vector3(122.0, 1.7, 262.0), Vector3(134.0, 4.0, 259.0), 70.0],
	"d_fr_sheriff": [Vector3(121.0, 1.7, 251.0), Vector3(112.0, 2.6, 252.0), 70.0],
	"d_fr_jail": [Vector3(117.0, 2.4, 244.0), Vector3(113.5, 2.9, 249.5), 60.0],
	"d_fr_candy": [Vector3(142.0, 1.7, 240.0), Vector3(151.0, 2.5, 245.0), 70.0],
	"d_fr_wagon": [Vector3(132.5, 1.9, 284.5), Vector3(136.0, 0.8, 288.0), 70.0],
	"d_fr_chuck": [Vector3(164.0, 1.7, 187.0), Vector3(164.0, 3.0, 196.0), 70.0],
	"d_w_haunted": [Vector3(92.0, 1.7, 238.0), Vector3(76.0, 5.0, 230.0), 70.0],
	"d_w_graves": [Vector3(57.0, 1.7, 243.0), Vector3(50.0, 0.6, 239.0), 70.0],
	"d_w_pirate": [Vector3(66.0, 2.5, 206.0), Vector3(63.0, 4.5, 194.5), 70.0],
	"d_w_karts": [Vector3(57.0, 1.7, 173.0), Vector3(61.0, 0.3, 168.0), 70.0],
	"d_w_pit": [Vector3(66.0, 1.7, 191.0), Vector3(66.0, 3.0, 183.0), 70.0],
	"d_w_windmill": [Vector3(53.0, 1.7, 259.0), Vector3(50.0, 6.0, 272.0), 70.0],
	"d_w_castle": [Vector3(68.0, 1.7, 277.0), Vector3(71.0, 2.0, 285.0), 70.0],
	"d_w_arcade": [Vector3(88.0, 1.7, 244.0), Vector3(83.6, 1.2, 242.0), 70.0],
	"d_tunnel": [Vector3(148.0, -2.3, 125.0), Vector3(148.0, -2.6, 145.0), 70.0],
	"d_tunnel_exit": [Vector3(148.0, -2.3, 45.0), Vector3(145.0, -2.3, 32.0), 75.0],
	"d_sign_golf": [Vector3(52.0, 2.2, 289.0), Vector3(45.0, 3.7, 287.5), 60.0],
	"d_sign_arcade": [Vector3(89.0, 1.7, 231.0), Vector3(89.0, 2.9, 238.0), 60.0],
	"d_sign_snacks": [Vector3(45.0, 1.7, 254.0), Vector3(39.0, 2.7, 253.0), 60.0],
	"d_sign_staff": [Vector3(147.0, -2.3, 150.0), Vector3(150.0, -2.4, 154.0), 60.0],
	"d_sign_candy": [Vector3(147.0, 1.7, 246.0), Vector3(151.0, 3.0, 245.0), 60.0],
	"d_sign_photo": [Vector3(134.0, 1.7, 226.0), Vector3(140.0, 3.0, 224.0), 60.0],
	"d_monorail": [Vector3(38.0, 7.7, 82.0), Vector3(28.0, 6.0, 100.0), 70.0],
	"sky_south": [Vector3(180, 110, 350), Vector3(180, 0, 170), 55.0],
	"sky_west": [Vector3(5, 90, 180), Vector3(170, 0, 180), 55.0],
	"sky_east": [Vector3(355, 90, 160), Vector3(180, 0, 160), 55.0],
	"sky_north": [Vector3(180, 90, 5), Vector3(180, 0, 190), 55.0],
	"gate": [Vector3(180, 1.7, 345), Vector3(180, 6, 300), 70.0],
	"hub": [Vector3(166, 1.7, 214), Vector3(180, 6, 170), 70.0],
	"frontier": [Vector3(165, 1.7, 296), Vector3(118, 3, 250), 70.0],
	"midway": [Vector3(196, 1.7, 296), Vector3(248, 3, 240), 70.0],
	"drop_tower": [Vector3(180, 1.7, 160), Vector3(180, 20, 80), 70.0],
	"coaster": [Vector3(140, 1.7, 160), Vector3(80, 10, 80), 70.0],
	"sky_wheel": [Vector3(220, 1.7, 200), Vector3(268, 18, 168), 70.0],
	"backlot": [Vector3(244, 1.7, 67), Vector3(320, 3, 67), 70.0],
	"hotel": [Vector3(60, 1.7, 175), Vector3(15, 8, 175), 70.0],
	"haunted": [Vector3(90, 1.7, 242), Vector3(56, 4, 228), 70.0],
	"splash": [Vector3(250, 1.7, 290), Vector3(310, 6, 250), 70.0],
	"perch_tower": [Vector3(180, 43.7, 94), Vector3(180, 0, 220), 70.0],
	"perch_wheel": [Vector3(292, 25.7, 156), Vector3(160, 0, 160), 70.0],
	# close head-height views (art step 1): the textures up close
	"close_booth": [Vector3(196, 1.7, 262), Vector3(202, 1.5, 271), 70.0],
	"close_carousel": [Vector3(180, 1.7, 190), Vector3(180, 2, 175), 70.0],
	"close_shop": [Vector3(141, 1.7, 201), Vector3(131, 2.5, 193.7), 70.0],
	"close_offices": [Vector3(283, 1.7, 86), Vector3(295, 3, 74), 70.0],
	"close_saloon": [Vector3(149, 1.7, 259), Vector3(137.8, 2.5, 252), 70.0],
	"close_cars": [Vector3(126, 1.7, 329), Vector3(119, 0.8, 337.5), 70.0],
	"close_haunted": [Vector3(62, 1.7, 214), Vector3(39, 3, 206), 70.0],
	# (art step 1, round 2): a door, paving and a kerb, an eave from under it, the hotel front, the lake edge, rides
	"close_door": [Vector3(267, 1.7, 211), Vector3(265, 1.8, 205), 70.0],
	"close_kerb": [Vector3(165, 1.7, 182), Vector3(161.5, 0, 176.4), 70.0],
	"close_eave": [Vector3(57, 1.7, 153), Vector3(54.4, 4.4, 151), 70.0],
	"close_hotel": [Vector3(38, 1.7, 182), Vector3(22, 3.5, 176), 70.0],
	"close_lake": [Vector3(326, 1.7, 210), Vector3(340, 0, 216), 70.0],
	# (art step 2, agent E): props everywhere, the backlot, east, splash, lake, parking, highway
	"e_rocks": [Vector3(262, 1.7, 168), Vector3(250, 2, 180), 70.0],
	"e_rocks_air": [Vector3(262, 22, 200), Vector3(255, 0, 175), 60.0],
	"e_junk": [Vector3(22, 1.7, 40), Vector3(12, 2, 34), 70.0],
	"e_parking": [Vector3(126, 1.7, 329), Vector3(119, 0.8, 340), 70.0],
	"e_parking_air": [Vector3(110, 18, 322), Vector3(125, 0, 345), 60.0],
	"e_splash_pool": [Vector3(265, 1.7, 270), Vector3(278, 0.3, 282), 70.0],
	"e_slides": [Vector3(294, 1.7, 280), Vector3(300, 6, 255), 70.0],
	"e_slides_air": [Vector3(270, 20, 300), Vector3(298, 4, 262), 60.0],
	"e_changing": [Vector3(300, 1.7, 280), Vector3(300, 2.6, 286), 70.0],
	"e_first_aid": [Vector3(272, 1.7, 287), Vector3(272, 2.6, 292), 70.0],
	"e_lake": [Vector3(326, 2.5, 160), Vector3(342, -0.5, 170), 70.0],
	"e_boatshed": [Vector3(314, 1.7, 230), Vector3(323, 2.5, 226), 70.0],
	"e_control": [Vector3(276, 1.7, 44), Vector3(266, 1.0, 39), 70.0],
	"e_switch": [Vector3(259, 1.6, 43), Vector3(259, 1.1, 39.5), 70.0],
	"e_floats": [Vector3(321, 2.5, 59), Vector3(302, 3, 45), 70.0],
	"e_workshop": [Vector3(270, 1.7, 75), Vector3(260, 1.0, 90), 70.0],
	"e_backlot_gate": [Vector3(286, 1.7, 115), Vector3(286, 2, 108), 70.0],
	"e_highway": [Vector3(200, 1.7, 32), Vector3(175, 6, 14), 70.0],
	"e_highway_deck": [Vector3(150, 9.7, 13), Vector3(200, 8, 13), 70.0],
	"e_shelter": [Vector3(300, 1.7, 182), Vector3(305, 2.5, 165), 70.0],
	"e_kiddie_fence": [Vector3(135, 1.7, 180), Vector3(135, 0.5, 174), 70.0],
	"e_bench": [Vector3(168, 1.7, 170), Vector3(168, 0.3, 165), 70.0],
	"e_topiary": [Vector3(158, 1.7, 323), Vector3(156, 1.5, 316), 70.0],
	"e_picnic": [Vector3(130, 1.7, 86), Vector3(130, 0.6, 78), 70.0],
	"e_sky_park": [Vector3(180, 70, 330), Vector3(180, 0, 220), 60.0],
	"close_swings": [Vector3(204, 1.7, 162), Vector3(214, 5, 150), 70.0],
	# (park cover round, agent H): the Splash Zone's pools and slide ends, the new cover in the grass
	"h_pools_air": [Vector3(270, 20, 300), Vector3(288, 0, 272), 60.0],
	"h_pool_red": [Vector3(276, 1.7, 274), Vector3(285, 0.5, 266), 70.0],
	"h_pool_yellow": [Vector3(300.5, 1.7, 274), Vector3(291, 0, 280), 70.0],
	"h_slide_end": [Vector3(281, 1.2, 272.5), Vector3(286, 1.2, 264), 70.0],
	"h_wave": [Vector3(264, 2.2, 291), Vector3(278, -0.8, 281), 70.0],
	"h_wave_deep": [Vector3(272, 1.7, 272), Vector3(282, -1.5, 282), 70.0],
	"h_cover_air": [Vector3(262, 22, 200), Vector3(255, 0, 175), 60.0],
	"h_cover_air_n": [Vector3(200, 24, 120), Vector3(180, 0, 90), 60.0],
	"h_bandstand": [Vector3(192, 1.7, 274), Vector3(184.2, 2, 267.9), 70.0],
	"h_shelter": [Vector3(202, 1.7, 216), Vector3(195.4, 1.5, 211.1), 70.0],
	"h_nook": [Vector3(160, 1.7, 73), Vector3(154.2, 1.2, 67.9), 70.0],
	"h_statue": [Vector3(159, 1.7, 107), Vector3(154.6, 2.5, 101.4), 70.0],
	"h_topiary": [Vector3(85, 1.7, 68), Vector3(78.9, 1.5, 63.1), 70.0],
	"h_shed_bins": [Vector3(218, 1.7, 72), Vector3(211.5, 1.5, 64), 70.0],
	"h_fountain": [Vector3(200, 1.7, 87), Vector3(195, 1.2, 81.9), 70.0],
	"h_cart": [Vector3(84, 1.7, 35.5), Vector3(88.6, 1.0, 30.6), 70.0],
	"h_haunted": [Vector3(92, 2.0, 232), Vector3(76, 5.0, 230), 70.0],
	"h_frontier": [Vector3(120, 12.0, 240), Vector3(134, 3.0, 262), 70.0],
}


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var out := "/tmp/park"
	var only: Array = []
	var shots: Array = []
	var atlas := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("atlas="): atlas = a.substr(6)
		if a.begins_with("out="): out = a.substr(4)
		if a.begins_with("only="): only = a.substr(5).split(",")
		if a.begins_with("shots="): shots = a.substr(6).split(";")
	DirAccess.make_dir_recursive_absolute(out)
	RaidMap.scene_path = "res://scenes/maps/park.tscn"
	root.size = Vector2i(1600, 900)
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	current_scene = main
	for i in 60:
		await process_frame
	for n in get_nodes_in_group("enemies"):
		n.queue_free()
	var spawner := main.get_node_or_null("EnemySpawner")
	if spawner != null:
		spawner.process_mode = Node.PROCESS_MODE_DISABLED
	var player := main.get_node("Player") as Node3D
	player.process_mode = Node.PROCESS_MODE_DISABLED
	player.global_position = Vector3(0, -300, 0)
	for c in main.get_children():
		if c is CanvasLayer: c.visible = false
	var hud := main.find_child("HUD", true, false)
	if hud: hud.visible = false
	var env := main.find_child("WorldEnvironment", true, false) as WorldEnvironment
	if env and env.environment:
		env.environment.fog_enabled = false
	if atlas != "":     # (try a repainted park atlas without importing it: park_touchup_options.py)
		var tex := ImageTexture.create_from_image(Image.load_from_file(atlas))
		for m in ["res://assets/materials/park_atlas.tres", "res://assets/materials/park_ground.tres"]:
			(load(m) as ShaderMaterial).set_shader_parameter("atlas", tex)
	var cam := Camera3D.new()
	cam.far = 1500.0
	main.add_child(cam)
	cam.make_current()
	for sh: String in shots:
		var q := sh.split(",")
		cam.fov = float(q[7]) if q.size() > 7 else 70.0
		cam.global_position = Vector3(float(q[1]), float(q[2]), float(q[3]))
		cam.look_at(Vector3(float(q[4]), float(q[5]), float(q[6])))
		await _shot("%s/%s.png" % [out, q[0]])
	if not shots.is_empty():
		quit(0)
		return
	if only.is_empty() or only.has("top"):
		root.size = Vector2i(1500, 1500)
		cam.projection = Camera3D.PROJECTION_ORTHOGONAL
		cam.size = 362.0
		cam.global_position = Vector3(0, 300, 0)
		cam.rotation_degrees = Vector3(-90, 0, 0)
		await _shot(out + "/top.png")
	root.size = Vector2i(1600, 900)
	cam.projection = Camera3D.PROJECTION_PERSPECTIVE
	for name: String in VIEWS:
		if not only.is_empty() and not only.has(name):
			continue
		var v: Array = VIEWS[name]
		var from: Vector3 = v[0]
		var at: Vector3 = v[1]
		cam.fov = v[2]
		cam.global_position = Vector3(from.x - 180, from.y, from.z - 180)
		cam.look_at(Vector3(at.x - 180, at.y, at.z - 180))
		await _shot("%s/%s.png" % [out, name])
	quit(0)


func _shot(path: String) -> void:
	for i in 12:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(path)
	print("park_view: ", path)
