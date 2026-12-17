"""Finds which parts of art/bg1-4.jpg may move: red = sky, green = water, blue = small lights, alpha = waterfall.
Output: art/mask1-4.png (read by backdrop.gdshader). Positions below are in 2048 x 1152 picture units."""
import os, cv2, numpy as np
ART = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "art")
W, H = 1024, 576
SKY = {1: [(140, 0, 480, 220), (300, 0, 1080, 130), (1640, 0, 1760, 130)], 2: [(230, 0, 1180, 100), (950, 100, 1250, 290), (1100, 0, 1650, 200), (0, 0, 600, 140)],
       3: [(1040, 0, 2040, 330), (1400, 330, 1800, 440)], 4: [(0, 0, 560, 560), (560, 0, 2040, 250), (1660, 250, 2040, 560)]}
LAND = {1: [(105, 370, 480, 700), (520, 260, 700, 600), (1160, 60, 1580, 1152), (0, 330, 100, 1152), (1850, 250, 2048, 1152), (940, 230, 1100, 600)],
        2: [(760, 200, 860, 800), (0, 160, 700, 420), (0, 420, 2048, 1152), (1650, 120, 2048, 1152)], 3: [(0, 0, 960, 1152), (0, 700, 2048, 1152), (1150, 440, 1330, 1152), (1390, 575, 2048, 720)],
        4: [(340, 700, 1800, 1152), (1120, 320, 1340, 700), (640, 320, 900, 560), (0, 690, 2048, 1152)]}
WATERLINE = {1: 885, 2: 865, 3: 880, 4: 790}
FALLS = {1: [(1455, 205, 1512, 505), (1495, 605, 1585, 885), (690, 470, 730, 655), (435, 612, 492, 790), (1372, 780, 1440, 885)]}
for i in range(1, 5):
    im = cv2.resize(cv2.imread(os.path.join(ART, f"bg{i}.jpg")), (W, H), interpolation=cv2.INTER_AREA)
    m = np.full((H, W), cv2.GC_PR_BGD, np.uint8)
    m[: H // 2] = cv2.GC_PR_FGD
    for x0, y0, x1, y1 in LAND[i]: m[y0 // 2:y1 // 2, x0 // 2:x1 // 2] = cv2.GC_BGD
    for x0, y0, x1, y1 in SKY[i]: m[y0 // 2:y1 // 2, x0 // 2:x1 // 2] = cv2.GC_FGD
    cv2.grabCut(im, m, None, np.zeros((1, 65)), np.zeros((1, 65)), 6, cv2.GC_INIT_WITH_MASK)
    sky = np.isin(m, (1, 3)).astype(np.uint8)
    sky = cv2.morphologyEx(sky, cv2.MORPH_OPEN, np.ones((5, 5), np.uint8))
    n, lab, st, _ = cv2.connectedComponentsWithStats(sky)
    sky = np.isin(lab, [k for k in range(1, n) if st[k, 4] > 900]).astype(np.uint8)
    sky = cv2.GaussianBlur(cv2.erode(sky, np.ones((5, 5), np.uint8)).astype(np.float32), (0, 0), 3)
    hsv = cv2.cvtColor(im, cv2.COLOR_BGR2HSV).astype(int)
    y = np.arange(H)[:, None] * 2.0
    dark = cv2.GaussianBlur(hsv[..., 2].astype(np.float32), (0, 0), 2)
    water = np.repeat(np.clip((y - WATERLINE[i]) / 45.0, 0, 1), W, 1)
    warm = (hsv[..., 0] > 5) & (hsv[..., 0] < 32) & (hsv[..., 1] > 85) & (hsv[..., 2] > (225 if i != 2 else 215)) & (sky < 0.3)
    warm[: int(H * (0.3 if i != 4 else 0.2))] = False
    if i == 1: warm[:] = False
    light = np.clip(cv2.GaussianBlur(cv2.dilate(warm.astype(np.float32), np.ones((3, 3))), (0, 0), 2.2) * 1.8, 0, 1)
    fall = np.zeros((H, W), np.float32)
    for x0, y0, x1, y1 in FALLS.get(i, []):
        b = np.zeros((H, W), np.float32); b[y0 // 2:y1 // 2, x0 // 2:x1 // 2] = 1
        loc = cv2.GaussianBlur(hsv[..., 2].astype(np.float32), (0, 0), 14)
        fall = np.maximum(fall, cv2.GaussianBlur(b * ((hsv[..., 2] > loc + 4) & (hsv[..., 1] < 70)), (0, 0), 1.4))
    out = np.dstack([light, water, sky, np.clip(1.0 - fall, 0, 1)])          # BGRA; alpha stored inverted
    cv2.imwrite(os.path.join(ART, f"mask{i}.png"), np.clip(out * 255, 0, 255).astype(np.uint8))
    print(i, "sky %.2f lights %.3f falls %.4f" % (sky.mean(), light.mean(), fall.mean()))
