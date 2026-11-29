-- P1-MOTION-005: パンチ・キック・構えの動き（キーフレーム）。scripts/combat_motion_poses.py が書き出す。手で書きかえない。
-- 書き方は CombatMotionSpecs と同じ。4〜6 番目の数字は位置（studs・LowerTorso だけ）。3 つ目の "S" は次のキーまでなめらかに・"L" は同じ速さ。
return {
	jab = {
		length = 0.3,
		frames = {
			{ 0, { Head = { -2.7, 23.8, 3.5 }, LeftHand = { 0, 0, 0 }, LeftLowerArm = { 81, 0, 0 }, LeftUpperArm = { 76.3, -25.8, 36.6 }, LowerTorso = { -3.3, -25, -1.4, 0, -0.26, 0.03 }, RightHand = { 0, 0, 0 }, RightLowerArm = { 81, 0, 0 }, RightUpperArm = { 76.3, 25.8, -36.6 }, UpperTorso = { -3, 1, 0.1 } }, "L" },
			{ 0.08, { Head = { -3.9, 51.3, 10.1 }, LeftHand = { 0, 0, 0 }, LeftLowerArm = { 0.1, 0, 0 }, LeftUpperArm = { 120.7, 2.7, -29.6 }, LowerTorso = { -4.8, -33.9, -2.7, 0, -0.28, -0.2 }, RightHand = { 0, 0, 0 }, RightLowerArm = { 81, 0, 0 }, RightUpperArm = { 76.3, 25.8, -36.6 }, UpperTorso = { -5.5, -17.8, -2.9 } }, "L" },
			{ 0.12, { Head = { -3.9, 51.3, 10.1 }, LeftHand = { 0, 0, 0 }, LeftLowerArm = { 0.2, 0, 0 }, LeftUpperArm = { 123.8, 6, -29.9 }, LowerTorso = { -4.8, -33.9, -2.7, 0, -0.28, -0.2 }, RightHand = { 0, 0, 0 }, RightLowerArm = { 81, 0, 0 }, RightUpperArm = { 76.3, 25.8, -36.6 }, UpperTorso = { -5.5, -17.8, -2.9 } }, "S" },
			{ 0.21, { Head = { -2.7, 34.6, 5.6 }, LeftHand = { 0, 0, 0 }, LeftLowerArm = { 130.9, 0, 0 }, LeftUpperArm = { 28, -19.8, -42.7 }, LowerTorso = { -3.4, -28, -1.6, 0, -0.26, -0.08 }, RightHand = { 0, 0, 0 }, RightLowerArm = { 81, 0, 0 }, RightUpperArm = { 76.3, 25.8, -36.6 }, UpperTorso = { -4.1, -6.9, -0.9 } }, "S" },
			{ 0.3, { Head = { -3.2, 29.7, 4.6 }, LeftHand = { 0, 0, 0 }, LeftLowerArm = { 81, 0, 0 }, LeftUpperArm = { 76.3, -25.8, 36.6 }, LowerTorso = { -3.3, -25, -1.4, 0, -0.24, 0 }, RightHand = { 0, 0, 0 }, RightLowerArm = { 81, 0, 0 }, RightUpperArm = { 76.3, 25.8, -36.6 }, UpperTorso = { -3, -5, -0.5 } }, "L" },
		},
	},
	straight = {
		length = 0.32,
		frames = {
			{ 0, { Head = { -4.1, 37.6, 6.2 }, LeftHand = { 0, 0, 0 }, LeftLowerArm = { 81, 0, 0 }, LeftUpperArm = { 76.3, -25.8, 36.6 }, LowerTorso = { -3.5, -30, -1.7, 0, -0.28, 0.05 }, RightHand = { 0, 0, 0 }, RightLowerArm = { 81, 0, 0 }, RightUpperArm = { 76.3, 25.8, -36.6 }, UpperTorso = { -3.1, -8, -0.8 } }, "L" },
			{ 0.08, { Head = { 1.3, -41.5, -7.1 }, LeftHand = { 0, 0, 0 }, LeftLowerArm = { 81, 0, 0 }, LeftUpperArm = { 76.3, -25.8, 36.6 }, LowerTorso = { -5.4, 21.9, 2, 0.02, -0.3, -0.3 }, RightHand = { 0, 0, 0 }, RightLowerArm = { 0.1, 0, 0 }, RightUpperArm = { 120, -3.4, 12.9 }, UpperTorso = { -7.7, 19.5, 4.3 } }, "L" },
			{ 0.13, { Head = { 1.3, -41.5, -7.1 }, LeftHand = { 0, 0, 0 }, LeftLowerArm = { 81, 0, 0 }, LeftUpperArm = { 76.3, -25.8, 36.6 }, LowerTorso = { -5.4, 21.9, 2, 0.02, -0.3, -0.3 }, RightHand = { 0, 0, 0 }, RightLowerArm = { 0.2, 0, 0 }, RightUpperArm = { 122.1, -8.3, 13 }, UpperTorso = { -7.7, 19.5, 4.3 } }, "S" },
			{ 0.22, { Head = { 0, -2, -0.3 }, LeftHand = { 0, 0, 0 }, LeftLowerArm = { 81, 0, 0 }, LeftUpperArm = { 76.3, -25.8, 36.6 }, LowerTorso = { -4, -5, -0.3, 0, -0.28, -0.12 }, RightHand = { 0, 0, 0 }, RightLowerArm = { 90.4, 0, 0 }, RightUpperArm = { 86.8, 33.3, -32 }, UpperTorso = { -4.1, 6.9, 1 } }, "S" },
			{ 0.32, { Head = { -3.2, 29.7, 4.6 }, LeftHand = { 0, 0, 0 }, LeftLowerArm = { 81, 0, 0 }, LeftUpperArm = { 76.3, -25.8, 36.6 }, LowerTorso = { -3.3, -25, -1.4, 0, -0.24, 0 }, RightHand = { 0, 0, 0 }, RightLowerArm = { 81, 0, 0 }, RightUpperArm = { 76.3, 25.8, -36.6 }, UpperTorso = { -3, -5, -0.5 } }, "L" },
		},
	},
	hook = {
		length = 0.33,
		frames = {
			{ 0, { Head = { -1, -13.8, -5.1 }, LeftHand = { 0, 0, 0 }, LeftLowerArm = { 119.1, 0, 0 }, LeftUpperArm = { 20.6, -44, -56.8 }, LowerTorso = { -4, 2, 0.1, -0.12, -0.34, -0.05 }, RightHand = { 0, 0, 0 }, RightLowerArm = { 81, 0, 0 }, RightUpperArm = { 76.3, 25.8, -36.6 }, UpperTorso = { -4.2, 11.9, 4.7 } }, "L" },
			{ 0.04, { Head = { -0.8, 21.8, 1.1 }, LeftHand = { 0, 0, 0 }, LeftLowerArm = { 101.6, 0, 0 }, LeftUpperArm = { 16.9, -6, -80.9 }, LowerTorso = { -4.4, -24.9, -1.9, -0.05, -0.32, -0.08 }, RightHand = { 0, 0, 0 }, RightLowerArm = { 81, 0, 0 }, RightUpperArm = { 76.3, 25.8, -36.6 }, UpperTorso = { -3, 3, 2.4 } }, "L" },
			{ 0.08, { Head = { -18.5, 70.4, 23.2 }, LeftHand = { 0, 0, 0 }, LeftLowerArm = { 112.6, 0, 0 }, LeftUpperArm = { 12.1, 17.9, -79.3 }, LowerTorso = { -5.2, -54.9, -4.3, 0.1, -0.3, -0.1 }, RightHand = { 0, 0, 0 }, RightLowerArm = { 81, 0, 0 }, RightUpperArm = { 76.3, 25.8, -36.6 }, UpperTorso = { -3.3, -16.9, -1.8 } }, "L" },
			{ 0.14, { Head = { -18.5, 70.4, 23.2 }, LeftHand = { 0, 0, 0 }, LeftLowerArm = { 119.1, 0, 0 }, LeftUpperArm = { 8, 2.7, -81.4 }, LowerTorso = { -5.2, -54.9, -4.3, 0.1, -0.3, -0.1 }, RightHand = { 0, 0, 0 }, RightLowerArm = { 81, 0, 0 }, RightUpperArm = { 76.3, 25.8, -36.6 }, UpperTorso = { -3.3, -16.9, -1.8 } }, "S" },
			{ 0.23, { Head = { -4.7, 41.5, 7.1 }, LeftHand = { 0, 0, 0 }, LeftLowerArm = { 140, 0, 0 }, LeftUpperArm = { 18, -9.6, -59.4 }, LowerTorso = { -3.7, -34.9, -2.1, 0, -0.28, -0.04 }, RightHand = { 0, 0, 0 }, RightLowerArm = { 81, 0, 0 }, RightUpperArm = { 76.3, 25.8, -36.6 }, UpperTorso = { -3, -7, -0.7 } }, "S" },
			{ 0.33, { Head = { -3.2, 29.7, 4.6 }, LeftHand = { 0, 0, 0 }, LeftLowerArm = { 81, 0, 0 }, LeftUpperArm = { 76.3, -25.8, 36.6 }, LowerTorso = { -3.3, -25, -1.4, 0, -0.24, 0 }, RightHand = { 0, 0, 0 }, RightLowerArm = { 81, 0, 0 }, RightUpperArm = { 76.3, 25.8, -36.6 }, UpperTorso = { -3, -5, -0.5 } }, "L" },
		},
	},
	uppercut = {
		length = 0.34,
		frames = {
			{ 0, { Head = { -0.5, 39.7, 13.1 }, LeftHand = { 0, 0, 0 }, LeftLowerArm = { 81, 0, 0 }, LeftUpperArm = { 76.3, -25.8, 36.6 }, LowerTorso = { -6.8, -27.8, -3.2, 0.12, -0.52, 0.02 }, RightHand = { 0, 0, 0 }, RightLowerArm = { 82.1, 0, 0 }, RightUpperArm = { 60.6, 46.5, -66.1 }, UpperTorso = { -8.3, -11.6, -7.9 } }, "L" },
			{ 0.04, { Head = { 2, 0.1, 2 }, LeftHand = { 0, 0, 0 }, LeftLowerArm = { 81, 0, 0 }, LeftUpperArm = { 76.3, -25.8, 36.6 }, LowerTorso = { -5, -5, -0.4, 0.08, -0.42, -0.1 }, RightHand = { 0, 0, 0 }, RightLowerArm = { 100, 0, 0 }, RightUpperArm = { 38.6, 27.2, -45.1 }, UpperTorso = { -5, 4.9, -1.1 } }, "L" },
			{ 0.08, { Head = { -16.4, -45.4, -8.2 }, LeftHand = { 0, 0, 0 }, LeftLowerArm = { 81, 0, 0 }, LeftUpperArm = { 76.3, -25.8, 36.6 }, LowerTorso = { 2.3, 28, -1.1, 0.02, -0.18, -0.25 }, RightHand = { 0, 0, 0 }, RightLowerArm = { 79.8, 0, 0 }, RightUpperArm = { 83.4, 3.7, -10.6 }, UpperTorso = { 3.3, 17.9, -1.6 } }, "L" },
			{ 0.15, { Head = { -19.3, -49.3, -9.4 }, LeftHand = { 0, 0, 0 }, LeftLowerArm = { 81, 0, 0 }, LeftUpperArm = { 76.3, -25.8, 36.6 }, LowerTorso = { 3.5, 30, -1.7, 0.02, -0.16, -0.25 }, RightHand = { 0, 0, 0 }, RightLowerArm = { 73.2, 0, 0 }, RightUpperArm = { 94.4, 12.6, -9.7 }, UpperTorso = { 4.4, 19.8, -2.5 } }, "S" },
			{ 0.24, { Head = { -3, 0, 0 }, LeftHand = { 0, 0, 0 }, LeftLowerArm = { 81, 0, 0 }, LeftUpperArm = { 76.3, -25.8, 36.6 }, LowerTorso = { -2, -5, -0.2, 0, -0.24, -0.1 }, RightHand = { 0, 0, 0 }, RightLowerArm = { 103.7, 0, 0 }, RightUpperArm = { 85.6, 37.7, -39.7 }, UpperTorso = { -3, 5, 0.4 } }, "S" },
			{ 0.34, { Head = { -3.2, 29.7, 4.6 }, LeftHand = { 0, 0, 0 }, LeftLowerArm = { 81, 0, 0 }, LeftUpperArm = { 76.3, -25.8, 36.6 }, LowerTorso = { -3.3, -25, -1.4, 0, -0.24, 0 }, RightHand = { 0, 0, 0 }, RightLowerArm = { 81, 0, 0 }, RightUpperArm = { 76.3, 25.8, -36.6 }, UpperTorso = { -3, -5, -0.5 } }, "L" },
		},
	},
	lowKick = {
		length = 0.5,
		frames = {
			{ 0, { Head = { -3.2, 29.7, 4.6 }, LeftFoot = { 17.9, -18.4, -2.5 }, LeftHand = { 0, 0, 0 }, LeftLowerArm = { 81, 0, 0 }, LeftLowerLeg = { -60.3, 0, 0 }, LeftUpperArm = { 76.3, -25.8, 36.6 }, LeftUpperLeg = { 48.9, 22.3, -18.2 }, LowerTorso = { -3.3, -25, -1.4, -0.1, -0.28, -0.05 }, RightFoot = { 23.2, -9, -19.1 }, RightHand = { 0, 0, 0 }, RightLowerArm = { 81, 0, 0 }, RightLowerLeg = { -67.5, 0, 0 }, RightUpperArm = { 76.3, 25.8, -36.6 }, RightUpperLeg = { 28.7, 1.6, 17.1 }, UpperTorso = { -3, -5, -0.5 } }, "L" },
			{ 0.07, { Head = { -4.4, -4.6, -5.7 }, LeftFoot = { 17.4, 26.8, -11.8 }, LeftHand = { 0, 0, 0 }, LeftLowerArm = { 81, 0, 0 }, LeftLowerLeg = { -72.5, 0, 0 }, LeftUpperArm = { 76.3, -25.8, 36.6 }, LeftUpperLeg = { 45.7, 18.3, 1.8 }, LowerTorso = { 0, 25, 4, -0.25, -0.26, -0.3 }, RightFoot = { -20, 0, 0 }, RightHand = { 0, 0, 0 }, RightLowerArm = { 81, 0, 0 }, RightLowerLeg = { -69.9, 0, 0 }, RightUpperArm = { 76.3, 25.8, -36.6 }, RightUpperLeg = { 54.3, -39.3, 89.7 }, UpperTorso = { -5.7, -19.6, -0.7 } }, "L" },
			{ 0.15, { Head = { -17.6, -36.8, -21.5 }, LeftFoot = { 12.7, 42.2, -8.4 }, LeftHand = { 0, 0, 0 }, LeftLowerArm = { 81, 0, 0 }, LeftLowerLeg = { -80.4, 0, 0 }, LeftUpperArm = { 76.3, -25.8, 36.6 }, LeftUpperLeg = { 50.3, 2.2, 19.8 }, LowerTorso = { 0, 72, 8, -0.28, -0.3, -0.35 }, RightFoot = { -35, 0, 0 }, RightHand = { 0, 0, 0 }, RightLowerArm = { 0, 0, 0 }, RightLowerLeg = { -67.4, 0, 0 }, RightUpperArm = { -47.4, -48.8, -15.4 }, RightUpperLeg = { 164.2, 25.7, 132.1 }, UpperTorso = { -7.3, -31.3, 1.4 } }, "L" },
			{ 0.21, { Head = { -23, -45.9, -26.5 }, LeftFoot = { 8.7, 40.9, -7.8 }, LeftHand = { 0, 0, 0 }, LeftLowerArm = { 81, 0, 0 }, LeftLowerLeg = { -79.6, 0, 0 }, LeftUpperArm = { 76.3, -25.8, 36.6 }, LeftUpperLeg = { 51.4, -3, 26.1 }, LowerTorso = { 0, 82, 8, -0.28, -0.3, -0.35 }, RightFoot = { -35, 0, 0 }, RightHand = { 0, 0, 0 }, RightLowerArm = { 0, 0, 0 }, RightLowerLeg = { -76, 0, 0 }, RightUpperArm = { -63.1, -43.5, -30.7 }, RightUpperLeg = { 162.9, 27.7, 135.8 }, UpperTorso = { -7.3, -31.3, 1.4 } }, "S" },
			{ 0.33, { Head = { -4.4, -4.7, -4.7 }, LeftFoot = { 12.9, 25.5, -11 }, LeftHand = { 0, 0, 0 }, LeftLowerArm = { 81, 0, 0 }, LeftLowerLeg = { -71.4, 0, 0 }, LeftUpperArm = { 76.3, -25.8, 36.6 }, LeftUpperLeg = { 52.3, 22.3, -3.9 }, LowerTorso = { -2.1, 20, 3.7, -0.15, -0.26, -0.2 }, RightFoot = { -15, 0, 0 }, RightHand = { 0, 0, 0 }, RightLowerArm = { 81, 0, 0 }, RightLowerLeg = { -81.6, 0, 0 }, RightUpperArm = { 76.3, 25.8, -36.6 }, RightUpperLeg = { 57.9, -29.3, 69.6 }, UpperTorso = { -2.9, -14.8, -0.2 } }, "S" },
			{ 0.5, { Head = { -3.2, 29.7, 4.6 }, LeftFoot = { 14.4, -21.6, 0.4 }, LeftHand = { 0, 0, 0 }, LeftLowerArm = { 81, 0, 0 }, LeftLowerLeg = { -54.5, 0, 0 }, LeftUpperArm = { 76.3, -25.8, 36.6 }, LeftUpperLeg = { 47.7, 23.4, -21.9 }, LowerTorso = { -3.3, -25, -1.4, 0, -0.24, 0 }, RightFoot = { 23.3, -14.8, -15.7 }, RightHand = { 0, 0, 0 }, RightLowerArm = { 81, 0, 0 }, RightLowerLeg = { -66.1, 0, 0 }, RightUpperArm = { 76.3, 25.8, -36.6 }, RightUpperLeg = { 27.4, 3.3, 10.7 }, UpperTorso = { -3, -5, -0.5 } }, "L" },
		},
	},
	middleKick = {
		length = 0.55,
		frames = {
			{ 0, { Head = { -3.2, 29.7, 4.6 }, LeftFoot = { 17.9, -18.4, -2.5 }, LeftHand = { 0, 0, 0 }, LeftLowerArm = { 81, 0, 0 }, LeftLowerLeg = { -60.3, 0, 0 }, LeftUpperArm = { 76.3, -25.8, 36.6 }, LeftUpperLeg = { 48.9, 22.3, -18.2 }, LowerTorso = { -3.3, -25, -1.4, -0.1, -0.28, -0.05 }, RightFoot = { 23.2, -9, -19.1 }, RightHand = { 0, 0, 0 }, RightLowerArm = { 81, 0, 0 }, RightLowerLeg = { -67.5, 0, 0 }, RightUpperArm = { 76.3, 25.8, -36.6 }, RightUpperLeg = { 28.7, 1.6, 17.1 }, UpperTorso = { -3, -5, -0.5 } }, "L" },
			{ 0.08, { Head = { -11.7, -8, -11.3 }, LeftFoot = { 15.4, 28.3, -12.9 }, LeftHand = { 0, 0, 0 }, LeftLowerArm = { 81, 0, 0 }, LeftLowerLeg = { -73, 0, 0 }, LeftUpperArm = { 76.3, -25.8, 36.6 }, LeftUpperLeg = { 42.4, 5.2, 2.5 }, LowerTorso = { 6.1, 34.8, 10.5, -0.28, -0.2, -0.28 }, RightFoot = { -30, 0, 0 }, RightHand = { 0, 0, 0 }, RightLowerArm = { 81, 0, 0 }, RightLowerLeg = { -94.1, 0, 0 }, RightUpperArm = { 76.3, 25.8, -36.6 }, RightUpperLeg = { 44.1, -16.3, 99.4 }, UpperTorso = { -9.1, -23.5, -4.3 } }, "L" },
			{ 0.15, { Head = { -41.5, -37.8, -41.8 }, LeftFoot = { 8.1, 39.8, -7.2 }, LeftHand = { 0, 0, 0 }, LeftLowerArm = { 81, 0, 0 }, LeftLowerLeg = { -81.3, 0, 0 }, LeftUpperArm = { 76.3, -25.8, 36.6 }, LeftUpperLeg = { 48.5, -24.5, 14 }, LowerTorso = { 0, 88, 32, -0.3, -0.12, -0.3 }, RightFoot = { -45, 0, 0 }, RightHand = { 0, 0, 0 }, RightLowerArm = { 0, 0, 0 }, RightLowerLeg = { -68.2, 0, 0 }, RightUpperArm = { -60.8, -20.8, -17.8 }, RightUpperLeg = { 135, 35.6, 110.6 }, UpperTorso = { -15.4, -33.4, -8.7 } }, "L" },
			{ 0.21, { Head = { -50.9, -44.7, -49.4 }, LeftFoot = { 4.9, 38.1, -6.3 }, LeftHand = { 0, 0, 0 }, LeftLowerArm = { 81, 0, 0 }, LeftLowerLeg = { -80.9, 0, 0 }, LeftUpperArm = { 76.3, -25.8, 36.6 }, LeftUpperLeg = { 48.9, -29.7, 20.5 }, LowerTorso = { -180, 82, -148, -0.3, -0.12, -0.3 }, RightFoot = { -45, 0, 0 }, RightHand = { 0, 0, 0 }, RightLowerArm = { 0, 0, 0 }, RightLowerLeg = { -80.5, 0, 0 }, RightUpperArm = { -71.9, -21, -32.2 }, RightUpperLeg = { 137.6, 40.2, 107.3 }, UpperTorso = { -15.4, -33.4, -8.7 } }, "S" },
			{ 0.35, { Head = { -9.8, -10.6, -9.8 }, LeftFoot = { 8.7, 27.5, -12.4 }, LeftHand = { 0, 0, 0 }, LeftLowerArm = { 81, 0, 0 }, LeftLowerLeg = { -67.9, 0, 0 }, LeftUpperArm = { 76.3, -25.8, 36.6 }, LeftUpperLeg = { 46.3, 7.7, 4.7 }, LowerTorso = { 2.4, 35, 8.6, -0.2, -0.2, -0.2 }, RightFoot = { -25, 0, 0 }, RightHand = { 0, 0, 0 }, RightLowerArm = { 81, 0, 0 }, RightLowerLeg = { -111.3, 0, 0 }, RightUpperArm = { 76.3, 25.8, -36.6 }, RightUpperLeg = { 56.4, -9.1, 89.7 }, UpperTorso = { -6.2, -22.3, -2.8 } }, "S" },
			{ 0.55, { Head = { -3.2, 29.7, 4.6 }, LeftFoot = { 14.4, -21.6, 0.4 }, LeftHand = { 0, 0, 0 }, LeftLowerArm = { 81, 0, 0 }, LeftLowerLeg = { -54.5, 0, 0 }, LeftUpperArm = { 76.3, -25.8, 36.6 }, LeftUpperLeg = { 47.7, 23.4, -21.9 }, LowerTorso = { -3.3, -25, -1.4, 0, -0.24, 0 }, RightFoot = { 23.3, -14.8, -15.7 }, RightHand = { 0, 0, 0 }, RightLowerArm = { 81, 0, 0 }, RightLowerLeg = { -66.1, 0, 0 }, RightUpperArm = { 76.3, 25.8, -36.6 }, RightUpperLeg = { 27.4, 3.3, 10.7 }, UpperTorso = { -3, -5, -0.5 } }, "L" },
		},
	},
	teep = {
		length = 0.5,
		frames = {
			{ 0, { Head = { -3.2, 29.7, 4.6 }, LeftFoot = { 14.7, -18.3, -2.6 }, LeftHand = { 0, 0, 0 }, LeftLowerArm = { 81, 0, 0 }, LeftLowerLeg = { -56.9, 0, 0 }, LeftUpperArm = { 76.3, -25.8, 36.6 }, LeftUpperLeg = { 48.6, 22.4, -18 }, LowerTorso = { -3.3, -25, -1.4, -0.1, -0.26, 0 }, RightFoot = { 21.5, -10.5, -18.3 }, RightHand = { 0, 0, 0 }, RightLowerArm = { 81, 0, 0 }, RightLowerLeg = { -66.8, 0, 0 }, RightUpperArm = { 76.3, 25.8, -36.6 }, RightUpperLeg = { 29.7, 2.4, 15.4 }, UpperTorso = { -3, -5, -0.5 } }, "L" },
			{ 0.08, { Head = { -12.2, 11.9, 1.7 }, LeftFoot = { 6.4, -11.5, -8.4 }, LeftHand = { 0, 0, 0 }, LeftLowerArm = { 81, 0, 0 }, LeftLowerLeg = { -38.4, 0, 0 }, LeftUpperArm = { 76.3, -25.8, 36.6 }, LeftUpperLeg = { 24.2, 5.6, 6.2 }, LowerTorso = { 6, -5, 0.5, -0.28, -0.14, -0.2 }, RightFoot = { 10, 0, 0 }, RightHand = { 0, 0, 0 }, RightLowerArm = { 81, 0, 0 }, RightLowerLeg = { -136.1, 0, 0 }, RightUpperArm = { 76.3, 25.8, -36.6 }, RightUpperLeg = { 124.2, 1.7, 3.5 }, UpperTorso = { -2, -7, 0.5 } }, "L" },
			{ 0.15, { Head = { -28.1, -7.9, -1.1 }, LeftFoot = { 5.5, 6.2, -7 }, LeftHand = { 0, 0, 0 }, LeftLowerArm = { 81, 0, 0 }, LeftLowerLeg = { -54.6, 0, 0 }, LeftUpperArm = { 76.3, -25.8, 36.6 }, LeftUpperLeg = { 19.5, -5.3, 13.9 }, LowerTorso = { 16.8, 17.3, -5.1, -0.25, -0.12, -0.42 }, RightFoot = { 5, 0, 0 }, RightHand = { 0, 0, 0 }, RightLowerArm = { 140, 0, 0 }, RightLowerLeg = { -4.8, 0, 0 }, RightUpperArm = { -35.4, 43.7, 20.2 }, RightUpperLeg = { 93.1, 3.6, 13.5 }, UpperTorso = { 4.3, -9.4, 3.5 } }, "L" },
			{ 0.22, { Head = { -28.1, -9.9, -1.4 }, LeftFoot = { 5.7, 5.9, -6.9 }, LeftHand = { 0, 0, 0 }, LeftLowerArm = { 81, 0, 0 }, LeftLowerLeg = { -54.7, 0, 0 }, LeftUpperArm = { 76.3, -25.8, 36.6 }, LeftUpperLeg = { 19.6, -6.8, 14.8 }, LowerTorso = { 17, 19.2, -5.7, -0.25, -0.12, -0.44 }, RightFoot = { 5, 0, 0 }, RightHand = { 0, 0, 0 }, RightLowerArm = { 140, 0, 0 }, RightLowerLeg = { -16.5, 0, 0 }, RightUpperArm = { -35, 44.2, 17.5 }, RightUpperLeg = { 98.8, 2, 15.6 }, UpperTorso = { 4.3, -9.4, 3.5 } }, "S" },
			{ 0.33, { Head = { -10.2, 11.9, 1.7 }, LeftFoot = { 10.2, -14, -6.4 }, LeftHand = { 0, 0, 0 }, LeftLowerArm = { 81, 0, 0 }, LeftLowerLeg = { -46, 0, 0 }, LeftUpperArm = { 76.3, -25.8, 36.6 }, LeftUpperLeg = { 30.3, 6.9, 2.9 }, LowerTorso = { 4, -5, 0.3, -0.2, -0.18, -0.2 }, RightFoot = { 15, 0, 0 }, RightHand = { 0, 0, 0 }, RightLowerArm = { 81, 0, 0 }, RightLowerLeg = { -132, 0, 0 }, RightUpperArm = { 76.3, 25.8, -36.6 }, RightUpperLeg = { 111.8, -0.2, 2.1 }, UpperTorso = { -2, -7, 0.2 } }, "S" },
			{ 0.5, { Head = { -3.2, 29.7, 4.6 }, LeftFoot = { 14.4, -21.6, 0.4 }, LeftHand = { 0, 0, 0 }, LeftLowerArm = { 81, 0, 0 }, LeftLowerLeg = { -54.5, 0, 0 }, LeftUpperArm = { 76.3, -25.8, 36.6 }, LeftUpperLeg = { 47.7, 23.4, -21.9 }, LowerTorso = { -3.3, -25, -1.4, 0, -0.24, 0 }, RightFoot = { 23.3, -14.8, -15.7 }, RightHand = { 0, 0, 0 }, RightLowerArm = { 81, 0, 0 }, RightLowerLeg = { -66.1, 0, 0 }, RightUpperArm = { 76.3, 25.8, -36.6 }, RightUpperLeg = { 27.4, 3.3, 10.7 }, UpperTorso = { -3, -5, -0.5 } }, "L" },
		},
	},
	knee = {
		length = 0.45,
		frames = {
			{ 0, { Head = { 1.7, 14.9, 2.1 }, LeftFoot = { 16.1, -20, -1.1 }, LeftHand = { 0, 0, 0 }, LeftLowerArm = { 72.5, 0, 0 }, LeftLowerLeg = { -59.3, 0, 0 }, LeftUpperArm = { 78.1, -44.9, 0 }, LeftUpperLeg = { 50.3, 22.1, -20.7 }, LowerTorso = { -3.3, -25, -1.4, -0.05, -0.28, 0 }, RightFoot = { 24, -12.3, -17.2 }, RightHand = { 0, 0, 0 }, RightLowerArm = { 0.1, 0, 0 }, RightLowerLeg = { -69.6, 0, 0 }, RightUpperArm = { 94.3, -31.7, -57.5 }, RightUpperLeg = { 30, 3, 13.4 }, UpperTorso = { -7.2, 9.8, 1.8 } }, "L" },
			{ 0.08, { Head = { -4, 5, 0.7 }, LeftFoot = { 9.5, -13.9, -6.5 }, LeftHand = { 0, 0, 0 }, LeftLowerArm = { 0.3, 0, 0 }, LeftLowerLeg = { -47.6, 0, 0 }, LeftUpperArm = { 81.3, 43.7, 47.6 }, LeftUpperLeg = { 34.4, 3, 5.7 }, LowerTorso = { 2, 0, 0, -0.2, -0.2, -0.2 }, RightFoot = { -25, 0, 0 }, RightHand = { 0, 0, 0 }, RightLowerArm = { 0.1, 0, 0 }, RightLowerLeg = { -112.4, 0, 0 }, RightUpperArm = { 91.9, -31.2, -37.9 }, RightUpperLeg = { 42.3, -3, 28 }, UpperTorso = { -6, -5, -0.3 } }, "L" },
			{ 0.15, { Head = { -22.1, -9.9, -1.4 }, LeftFoot = { -12.7, 18.1, 2.5 }, LeftHand = { 0, 0, 0 }, LeftLowerArm = { 13.2, 0, 0 }, LeftLowerLeg = { -61.7, 0, 0 }, LeftUpperArm = { 37.7, 17.6, 54.9 }, LeftUpperLeg = { 21.6, -11.2, 19.9 }, LowerTorso = { 17.6, 24, -7.3, -0.25, 0, -0.45 }, RightFoot = { -40, 0, 0 }, RightHand = { 0, 0, 0 }, RightLowerArm = { 109.1, 0, 0 }, RightLowerLeg = { -140, 0, 0 }, RightUpperArm = { -6.6, 33.4, -5.9 }, RightUpperLeg = { 94.9, 22.9, 33.1 }, UpperTorso = { -1.5, -14.5, 3.7 } }, "L" },
			{ 0.21, { Head = { -22.2, -11.9, -1.7 }, LeftFoot = { -13, 17.9, 2.5 }, LeftHand = { 0, 0, 0 }, LeftLowerArm = { 18.4, 0, 0 }, LeftLowerLeg = { -61.7, 0, 0 }, LeftUpperArm = { 40.2, 5.9, 53.5 }, LeftUpperLeg = { 22, -11.8, 20.4 }, LowerTorso = { 17.7, 24.9, -7.7, -0.25, 0, -0.45 }, RightFoot = { -40, 0, 0 }, RightHand = { 0, 0, 0 }, RightLowerArm = { 114.2, 0, 0 }, RightLowerLeg = { -140, 0, 0 }, RightUpperArm = { -14.4, 34.7, -4.8 }, RightUpperLeg = { 96.5, 25.6, 34 }, UpperTorso = { -1.6, -13.6, 3.5 } }, "S" },
			{ 0.45, { Head = { -3.2, 29.7, 4.6 }, LeftFoot = { 14.4, -21.6, 0.4 }, LeftHand = { 0, 0, 0 }, LeftLowerArm = { 81, 0, 0 }, LeftLowerLeg = { -54.5, 0, 0 }, LeftUpperArm = { 76.3, -25.8, 36.6 }, LeftUpperLeg = { 47.7, 23.4, -21.9 }, LowerTorso = { -3.3, -25, -1.4, 0, -0.24, 0 }, RightFoot = { 23.3, -14.8, -15.7 }, RightHand = { 0, 0, 0 }, RightLowerArm = { 81, 0, 0 }, RightLowerLeg = { -66.1, 0, 0 }, RightUpperArm = { 76.3, 25.8, -36.6 }, RightUpperLeg = { 27.4, 3.3, 10.7 }, UpperTorso = { -3, -5, -0.5 } }, "L" },
		},
	},
	highKick = {
		length = 0.9,
		frames = {
			{ 0, { Head = { -3.2, 29.7, 4.6 }, LeftFoot = { 15.4, -21.6, 0.4 }, LeftHand = { 0, 0, 0 }, LeftLowerArm = { 81, 0, 0 }, LeftLowerLeg = { -56.9, 0, 0 }, LeftUpperArm = { 76.3, -25.8, 36.6 }, LeftUpperLeg = { 49.1, 22.9, -22.4 }, LowerTorso = { -3.3, -25, -1.4, 0, -0.26, 0 }, RightFoot = { 24.4, -14.6, -15.8 }, RightHand = { 0, 0, 0 }, RightLowerArm = { 81, 0, 0 }, RightLowerLeg = { -68.1, 0, 0 }, RightUpperArm = { 76.3, 25.8, -36.6 }, RightUpperLeg = { 28.4, 3.4, 10.8 }, UpperTorso = { -3, -5, -0.5 } }, "S" },
			{ 0.13, { Head = { -7.8, 50.9, 16.4 }, LeftFoot = { 24.7, -27.1, 5.8 }, LeftHand = { 0, 0, 0 }, LeftLowerArm = { 81, 0, 0 }, LeftLowerLeg = { -75.7, 0, 0 }, LeftUpperArm = { 76.3, -25.8, 36.6 }, LeftUpperLeg = { 66.5, 24.1, -45.7 }, LowerTorso = { -6.3, -37.8, -3.9, 0.1, -0.45, 0.08 }, RightFoot = { 30.5, -18.6, -13.3 }, RightHand = { 0, 0, 0 }, RightLowerArm = { 63.7, 0, 0 }, RightLowerLeg = { -89.1, 0, 0 }, RightUpperArm = { 109, 23.5, -79.8 }, RightUpperLeg = { 47.5, 15.9, -3.9 }, UpperTorso = { -5.3, -13.8, -6.5 } }, "S" },
			{ 0.22, { Head = { -16.8, -7.6, -17.3 }, LeftFoot = { 12.7, 29, -13.4 }, LeftHand = { 0, 0, 0 }, LeftLowerArm = { 81, 0, 0 }, LeftLowerLeg = { -72.6, 0, 0 }, LeftUpperArm = { 76.3, -25.8, 36.6 }, LeftUpperLeg = { 40.6, -2.5, 0.2 }, LowerTorso = { 10.4, 39.5, 15.3, -0.28, -0.15, -0.22 }, RightFoot = { -35, 0, 0 }, RightHand = { 0, 0, 0 }, RightLowerArm = { 81, 0, 0 }, RightLowerLeg = { -111.6, 0, 0 }, RightUpperArm = { 76.3, 25.8, -36.6 }, RightUpperLeg = { 32.8, 8.2, 95.5 }, UpperTorso = { -12.3, -25.2, -5.3 } }, "L" },
			{ 0.3, { Head = { -56.1, -30.9, -47.3 }, LeftFoot = { 10.1, 37.1, -5.6 }, LeftHand = { 0, 0, 0 }, LeftLowerArm = { 81, 0, 0 }, LeftLowerLeg = { -87.1, 0, 0 }, LeftUpperArm = { 76.3, -25.8, 36.6 }, LeftUpperLeg = { 35.6, -46.1, -6.2 }, LowerTorso = { -180, 85, -122, -0.32, 0, -0.22 }, RightFoot = { -45, 0, 0 }, RightHand = { 0, 0, 0 }, RightLowerArm = { 0, 0, 0 }, RightLowerLeg = { -41.6, 0, 0 }, RightUpperArm = { -60.6, 6.2, -19.6 }, RightUpperLeg = { 150.6, 31.1, 105.3 }, UpperTorso = { -25.6, -26.5, -17 } }, "L" },
			{ 0.37, { Head = { -59.4, -34.7, -48.4 }, LeftFoot = { 6.9, 35.7, -5 }, LeftHand = { 0, 0, 0 }, LeftLowerArm = { 81, 0, 0 }, LeftLowerLeg = { -85.8, 0, 0 }, LeftUpperArm = { 76.3, -25.8, 36.6 }, LeftUpperLeg = { 33.4, -51.1, 2.5 }, LowerTorso = { -180, 72, -124, -0.32, 0, -0.22 }, RightFoot = { -45, 0, 0 }, RightHand = { 0, 0, 0 }, RightLowerArm = { 0, 0, 0 }, RightLowerLeg = { -62.9, 0, 0 }, RightUpperArm = { -71.6, 0.1, -37.2 }, RightUpperLeg = { 149.7, 34.3, 100.2 }, UpperTorso = { -23.8, -26.9, -16.7 } }, "S" },
			{ 0.55, { Head = { -17.7, -24.2, -19.3 }, LeftFoot = { 3.9, 27.7, -12.7 }, LeftHand = { 0, 0, 0 }, LeftLowerArm = { 81, 0, 0 }, LeftLowerLeg = { -67.1, 0, 0 }, LeftUpperArm = { 76.3, -25.8, 36.6 }, LeftUpperLeg = { 43.8, -9.7, 13.6 }, LowerTorso = { 7, 54.8, 12.3, -0.25, -0.16, -0.2 }, RightFoot = { -30, 0, 0 }, RightHand = { 0, 0, 0 }, RightLowerArm = { 81, 0, 0 }, RightLowerLeg = { -115.9, 0, 0 }, RightUpperArm = { 76.3, 25.8, -36.6 }, RightUpperLeg = { 53.7, -4.1, 98.9 }, UpperTorso = { -10.6, -25, -4.9 } }, "S" },
			{ 0.72, { Head = { -0.6, 21.8, 3.2 }, LeftFoot = { 14.7, -18.8, -2.3 }, LeftHand = { 0, 0, 0 }, LeftLowerArm = { 81, 0, 0 }, LeftLowerLeg = { -63.8, 0, 0 }, LeftUpperArm = { 76.3, -25.8, 36.6 }, LeftUpperLeg = { 54.4, 13.9, -13 }, LowerTorso = { -4.1, -15, -1.1, -0.05, -0.34, 0 }, RightFoot = { 29, -11, -18.1 }, RightHand = { 0, 0, 0 }, RightLowerArm = { 81, 0, 0 }, RightLowerLeg = { -73.4, 0, 0 }, RightUpperArm = { 76.3, 25.8, -36.6 }, RightUpperLeg = { 29.9, -6.7, 19.3 }, UpperTorso = { -4.1, -6.9, -1 } }, "S" },
			{ 0.9, { Head = { -3.2, 29.7, 4.6 }, LeftFoot = { 14.4, -21.6, 0.4 }, LeftHand = { 0, 0, 0 }, LeftLowerArm = { 81, 0, 0 }, LeftLowerLeg = { -54.5, 0, 0 }, LeftUpperArm = { 76.3, -25.8, 36.6 }, LeftUpperLeg = { 47.7, 23.4, -21.9 }, LowerTorso = { -3.3, -25, -1.4, 0, -0.24, 0 }, RightFoot = { 23.3, -14.8, -15.7 }, RightHand = { 0, 0, 0 }, RightLowerArm = { 81, 0, 0 }, RightLowerLeg = { -66.1, 0, 0 }, RightUpperArm = { 76.3, 25.8, -36.6 }, RightUpperLeg = { 27.4, 3.3, 10.7 }, UpperTorso = { -3, -5, -0.5 } }, "L" },
		},
	},
	stance = {
		length = 0.64,
		loop = true,
		frames = {
			{ 0, { Head = { -3.2, 29.7, 4.6 }, LeftFoot = { 14.4, -21.6, 0.4 }, LeftHand = { 0, 0, 0 }, LeftLowerArm = { 81, 0, 0 }, LeftLowerLeg = { -54.5, 0, 0 }, LeftUpperArm = { 76.3, -25.8, 36.6 }, LeftUpperLeg = { 47.7, 23.4, -21.9 }, LowerTorso = { -3.3, -25, -1.4, 0, -0.24, 0 }, RightFoot = { 23.3, -14.8, -15.7 }, RightHand = { 0, 0, 0 }, RightLowerArm = { 81, 0, 0 }, RightLowerLeg = { -66.1, 0, 0 }, RightUpperArm = { 76.3, 25.8, -36.6 }, RightUpperLeg = { 27.4, 3.3, 10.7 }, UpperTorso = { -3, -5, -0.5 } }, "S" },
			{ 0.32, { Head = { -1.2, 29.7, 4.6 }, LeftFoot = { 18.2, -21.6, 0.4 }, LeftHand = { 0, 0, 0 }, LeftLowerArm = { 81, 0, 0 }, LeftLowerLeg = { -63.7, 0, 0 }, LeftUpperArm = { 76.3, -25.8, 36.6 }, LeftUpperLeg = { 53.1, 21.3, -24 }, LowerTorso = { -3.3, -25, -1.4, 0, -0.32, 0 }, RightFoot = { 27.4, -14, -16.2 }, RightHand = { 0, 0, 0 }, RightLowerArm = { 81, 0, 0 }, RightLowerLeg = { -74, 0, 0 }, RightUpperArm = { 76.3, 25.8, -36.6 }, RightUpperLeg = { 31.1, 3.8, 11.3 }, UpperTorso = { -5, -5, -0.7 } }, "S" },
			{ 0.64, { Head = { -3.2, 29.7, 4.6 }, LeftFoot = { 14.4, -21.6, 0.4 }, LeftHand = { 0, 0, 0 }, LeftLowerArm = { 81, 0, 0 }, LeftLowerLeg = { -54.5, 0, 0 }, LeftUpperArm = { 76.3, -25.8, 36.6 }, LeftUpperLeg = { 47.7, 23.4, -21.9 }, LowerTorso = { -3.3, -25, -1.4, 0, -0.24, 0 }, RightFoot = { 23.3, -14.8, -15.7 }, RightHand = { 0, 0, 0 }, RightLowerArm = { 81, 0, 0 }, RightLowerLeg = { -66.1, 0, 0 }, RightUpperArm = { 76.3, 25.8, -36.6 }, RightUpperLeg = { 27.4, 3.3, 10.7 }, UpperTorso = { -3, -5, -0.5 } }, "L" },
		},
	},
	stanceMove = {
		length = 0.64,
		loop = true,
		frames = {
			{ 0, { Head = { -2.2, 11.9, 1.7 }, LeftHand = { 0, 0, 0 }, LeftLowerArm = { 121.2, 0, 0 }, LeftUpperArm = { 54.4, -42.6, 4.7 }, RightHand = { 0, 0, 0 }, RightLowerArm = { 103.8, 0, 0 }, RightUpperArm = { 84.9, 39.6, -45.5 }, UpperTorso = { -6.1, -11.9, -1.3 } }, "L" },
			{ 0.64, { Head = { -2.2, 11.9, 1.7 }, LeftHand = { 0, 0, 0 }, LeftLowerArm = { 121.2, 0, 0 }, LeftUpperArm = { 54.4, -42.6, 4.7 }, RightHand = { 0, 0, 0 }, RightLowerArm = { 103.8, 0, 0 }, RightUpperArm = { 84.9, 39.6, -45.5 }, UpperTorso = { -6.1, -11.9, -1.3 } }, "L" },
		},
	},
	jabLegs = {
		length = 0.3,
		frames = {
			{ 0, { LeftFoot = { 14.1, -21.5, 0.3 }, LeftLowerLeg = { -56.2, 0, 0 }, LeftUpperLeg = { 49.7, 22.6, -22.5 }, RightFoot = { 23.9, -15.3, -15.4 }, RightLowerLeg = { -68.9, 0, 0 }, RightUpperLeg = { 29.6, 3.8, 10 } }, "L" },
			{ 0.08, { LeftFoot = { 18.4, -22.4, 1.8 }, LeftLowerLeg = { -60, 0, 0 }, LeftUpperLeg = { 53.8, 28.3, -31.6 }, RightFoot = { 26, -9.4, -18.8 }, RightLowerLeg = { -65.7, 0, 0 }, RightUpperLeg = { 25.6, 8.8, 13.3 } }, "L" },
			{ 0.12, { LeftFoot = { 18.4, -22.4, 1.8 }, LeftLowerLeg = { -60, 0, 0 }, LeftUpperLeg = { 53.8, 28.3, -31.6 }, RightFoot = { 26, -9.4, -18.8 }, RightLowerLeg = { -65.7, 0, 0 }, RightUpperLeg = { 25.6, 8.8, 13.3 } }, "S" },
			{ 0.21, { LeftFoot = { 20, -22.4, 1.1 }, LeftLowerLeg = { -58.9, 0, 0 }, LeftUpperLeg = { 47.8, 26, -24.9 }, RightFoot = { 24.9, -12.8, -16.9 }, RightLowerLeg = { -66.4, 0, 0 }, RightUpperLeg = { 26.2, 5, 11.8 } }, "S" },
			{ 0.3, { LeftFoot = { 14.4, -21.6, 0.4 }, LeftLowerLeg = { -54.5, 0, 0 }, LeftUpperLeg = { 47.7, 23.4, -21.9 }, RightFoot = { 23.3, -14.8, -15.7 }, RightLowerLeg = { -66.1, 0, 0 }, RightUpperLeg = { 27.4, 3.3, 10.7 } }, "L" },
		},
	},
	straightLegs = {
		length = 0.32,
		frames = {
			{ 0, { LeftFoot = { 16, -22.1, 0.9 }, LeftLowerLeg = { -58.9, 0, 0 }, LeftUpperLeg = { 52.4, 25.5, -27.9 }, RightFoot = { 23.3, -15.4, -15.3 }, RightLowerLeg = { -71.9, 0, 0 }, RightUpperLeg = { 33.6, 8.8, 7 } }, "L" },
			{ 0.08, { LeftFoot = { 12.8, -22.1, 0.1 }, LeftLowerLeg = { -58.9, 0, 0 }, LeftUpperLeg = { 52.2, -10.3, 10.8 }, RightFoot = { 27.6, -0.5, -7.1 }, RightLowerLeg = { -66.9, 0, 0 }, RightUpperLeg = { 6.2, -22.1, 5.7 } }, "L" },
			{ 0.13, { LeftFoot = { 12.8, -22.1, 0.1 }, LeftLowerLeg = { -58.9, 0, 0 }, LeftUpperLeg = { 52.2, -10.3, 10.8 }, RightFoot = { 27.6, -0.5, -7.1 }, RightLowerLeg = { -66.9, 0, 0 }, RightUpperLeg = { 6.2, -22.1, 5.7 } }, "S" },
			{ 0.22, { LeftFoot = { 13.9, -20.2, -1.2 }, LeftLowerLeg = { -58.1, 0, 0 }, LeftUpperLeg = { 48.4, 8.1, -6.4 }, RightFoot = { 29.2, -9.4, -19.1 }, RightLowerLeg = { -60.1, 0, 0 }, RightUpperLeg = { 17.8, -21.5, 21.4 } }, "S" },
			{ 0.32, { LeftFoot = { 14.4, -21.6, 0.4 }, LeftLowerLeg = { -54.5, 0, 0 }, LeftUpperLeg = { 47.7, 23.4, -21.9 }, RightFoot = { 23.3, -14.8, -15.7 }, RightLowerLeg = { -66.1, 0, 0 }, RightUpperLeg = { 27.4, 3.3, 10.7 } }, "L" },
		},
	},
	hookLegs = {
		length = 0.33,
		frames = {
			{ 0, { LeftFoot = { 9.3, -16.1, -4.8 }, LeftLowerLeg = { -60.3, 0, 0 }, LeftUpperLeg = { 53.6, 3, 3.6 }, RightFoot = { 29.1, -3, -22.8 }, RightLowerLeg = { -65.4, 0, 0 }, RightUpperLeg = { 25.3, -28.8, 33.2 } }, "L" },
			{ 0.04, { LeftFoot = { -0.5, -38.9, -19.4 }, LeftLowerLeg = { -88.5, 0, 0 }, LeftUpperLeg = { 57.9, -2.7, -5.1 }, RightFoot = { 27.1, -9.8, -18.7 }, RightLowerLeg = { -71.2, 0, 0 }, RightUpperLeg = { 29.5, 1.8, 16.2 } }, "L" },
			{ 0.08, { LeftFoot = { 13.9, -49.4, -14 }, LeftLowerLeg = { -84.2, 0, 0 }, LeftUpperLeg = { 45.3, 21.2, -36.5 }, RightFoot = { 22.7, -13.3, -16.4 }, RightLowerLeg = { -73.5, 0, 0 }, RightUpperLeg = { 40.5, 29.1, -6 } }, "L" },
			{ 0.14, { LeftFoot = { 13.9, -49.4, -14 }, LeftLowerLeg = { -84.2, 0, 0 }, LeftUpperLeg = { 45.3, 21.2, -36.5 }, RightFoot = { 22.7, -13.3, -16.4 }, RightLowerLeg = { -73.5, 0, 0 }, RightUpperLeg = { 40.5, 29.1, -6 } }, "S" },
			{ 0.23, { LeftFoot = { 21.7, -23.4, 2.2 }, LeftLowerLeg = { -61.3, 0, 0 }, LeftUpperLeg = { 51.7, 30.4, -32.7 }, RightFoot = { 23.6, -13.3, -16.6 }, RightLowerLeg = { -70.5, 0, 0 }, RightUpperLeg = { 32.1, 12.3, 7.3 } }, "S" },
			{ 0.33, { LeftFoot = { 14.4, -21.6, 0.4 }, LeftLowerLeg = { -54.5, 0, 0 }, LeftUpperLeg = { 47.7, 23.4, -21.9 }, RightFoot = { 23.3, -14.8, -15.7 }, RightLowerLeg = { -66.1, 0, 0 }, RightUpperLeg = { 27.4, 3.3, 10.7 } }, "L" },
		},
	},
	uppercutLegs = {
		length = 0.34,
		frames = {
			{ 0, { LeftFoot = { 26.4, -26.4, 5 }, LeftLowerLeg = { -82.1, 0, 0 }, LeftUpperLeg = { 67.9, 16.7, -36.6 }, RightFoot = { 38.9, -18.6, -13.3 }, RightLowerLeg = { -92.8, 0, 0 }, RightUpperLeg = { 42.4, 8.2, 3.6 } }, "L" },
			{ 0.04, { LeftFoot = { 19.1, -22.8, 1.2 }, LeftLowerLeg = { -72.1, 0, 0 }, LeftUpperLeg = { 59, 6.8, -11 }, RightFoot = { 28.1, -5.7, -4.7 }, RightLowerLeg = { -95.6, 0, 0 }, RightUpperLeg = { 34.5, 6.5, -3.5 } }, "L" },
			{ 0.08, { LeftFoot = { 1.6, -22.5, 0.4 }, LeftLowerLeg = { -39.5, 0, 0 }, LeftUpperLeg = { 37.8, -16.2, 12.7 }, RightFoot = { 19.7, 0, -7.4 }, RightLowerLeg = { -55.3, 0, 0 }, RightUpperLeg = { -5, -28.7, 4.4 } }, "L" },
			{ 0.15, { LeftFoot = { -0.5, -22.7, 0.5 }, LeftLowerLeg = { -35.5, 0, 0 }, LeftUpperLeg = { 35.4, -18.1, 13.2 }, RightFoot = { 18.2, 0.4, -7.5 }, RightLowerLeg = { -52, 0, 0 }, RightUpperLeg = { -8.2, -31, 3.5 } }, "S" },
			{ 0.24, { LeftFoot = { 11, -20.2, -1.2 }, LeftLowerLeg = { -52.8, 0, 0 }, LeftUpperLeg = { 43.8, 8.4, -6 }, RightFoot = { 26.8, -10.6, -18.4 }, RightLowerLeg = { -56.7, 0, 0 }, RightUpperLeg = { 14.6, -21.2, 19.8 } }, "S" },
			{ 0.34, { LeftFoot = { 14.4, -21.6, 0.4 }, LeftLowerLeg = { -54.5, 0, 0 }, LeftUpperLeg = { 47.7, 23.4, -21.9 }, RightFoot = { 23.3, -14.8, -15.7 }, RightLowerLeg = { -66.1, 0, 0 }, RightUpperLeg = { 27.4, 3.3, 10.7 } }, "L" },
		},
	},
}
