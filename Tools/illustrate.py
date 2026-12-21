"""Setline pictograms. Coordinates use a 100-unit circular canvas."""


PALETTE = dict(
    P=("#e3e5ff", "#565aee", "#3336a2"),
    T=("#ffedce", "#e9801c", "#a64c18"),
    L=("#ffe0e6", "#ee4564", "#ae2649"),
    C=("#d5f5df", "#1aaf83", "#00745b"),
    A=("#d5efff", "#2096de", "#0860a0"),
)


def draw(group, kit, pose, name):
    bg, jersey, trim = PALETTE[group]
    ink, metal, dusk, skin, hair, sole = (
        "#18223a",
        "#51647c",
        "#a66a52",
        "#eea372",
        "#152037",
        "#f9fafb",
    )
    shapes = []
    push = shapes.append

    def line(coords, w=3, c=ink):
        seq = " ".join(f"{a:.2f},{b:.2f}" for a, b in coords)
        push(f'<polyline points="{seq}" fill="none" stroke="{c}" stroke-width="{w}"/>')

    def dot(pos, r, c=ink):
        x, y = pos
        push(f'<circle cx="{x}" cy="{y}" r="{r}" fill="{c}"/>')

    def rect(x, y, w, h, c=ink, r=1):
        push(f'<rect x="{x}" y="{y}" width="{w}" height="{h}" rx="{r}" fill="{c}"/>')

    def ring(pos, r, c=ink, thickness=2):
        dot(pos, r, c)
        dot(pos, r - thickness, bg)

    def at(a, b, t):
        return a[0] + t * (b[0] - a[0]), a[1] + t * (b[1] - a[1])

    def rail(x=83):
        line([(x, 80), (x, 21), (x - 7, 21)], 3, metal)
        rect(x - 5, 50, 9, 22, ink, 2)
        for i in (55, 60, 65):
            line([(x - 4, i), (x + 3, i)], 1, metal)
        dot((x - 7, 21), 3)

    def bench(y=57, a=18, b=66):
        for x in (a + 6, b - 6):
            line([(x, y), (x, 79)], 3.5, metal)
        line([(a, y), (b, y)], 6, ink)

    def plate(p, r=7):
        dot(p, r)
        dot(p, r * 0.71, metal)
        dot(p, r * 0.45, ink)
        dot(p, r * 0.17, sole)

    def gear(p, kind=kit):
        x, y = p
        if kind in ("bb", "ez", "smith", "trap", "safety", "land", "plate"):
            plate(p, 8.3 if kind != "ez" else 6.6)
        elif kind == "db":
            line([(x - 6, y), (x + 6, y)], 2.6, metal)
            for dx in (-5, 5):
                rect(x + dx - 2, y - 5, 4, 10, ink, 1.4)
                rect(x + dx - 1, y - 4, 1.1, 5, metal)
        elif kind == "kb":
            ring((x, y + 3), 4.7, ink, 2.6)
            dot((x, y + 8), 6)
            dot((x - 1.4, y + 6), 1.5, metal)
        elif kind == "sand":
            rect(x - 10, y - 6, 20, 12, metal, 5)
            line([(x - 5, y - 4), (x - 5, y + 4)], 2)
        elif kind == "ball":
            dot(p, 7, trim)
            line([(x - 3, y - 5), (x + 1, y), (x - 2, y + 5)], 1.5, sole)
        elif kind == "machine":
            line([(x, y), (x + 6, y), (83, 42)], 3.5, metal)
            dot((83, 42), 4)

    def athlete(
        head,
        shoulder,
        hip,
        knee,
        foot,
        elbow,
        hand,
        *,
        leg2=None,
        arm2=None,
        lift=False,
        face=1,
        crouch=False,
    ):
        def leg(k, f, far):
            a, b = f
            color = metal if far else ink
            line([hip, k, f], 5.8, dusk if far else skin)
            line([hip, k], 8.2, color)
            line([at(k, f, 0.68), f], 5.9, color)
            line([f, (a + face * 4.3, b + 1)], 4.5, color)
            if not far:
                line([(a - 1, b + 2), (a + face * 6, b + 2)], 1.2, sole)

        if leg2:
            leg(*leg2, True)
        if arm2:
            line([shoulder, *arm2], 5, dusk)
        leg(knee, foot, False)
        line([head, shoulder], 5.3, dusk)
        line([hip, shoulder], 12, trim)
        line([at(hip, shoulder, 0.15), shoulder], 11.7, jersey)
        line([at(hip, shoulder, 0.09), at(hip, shoulder, 0.63)], 2.3, trim)
        dot(hip, 6.6, ink)
        x, y = head
        dot(head, 6.25, skin)
        dot((x + face * 5, y + 1), 1.5, skin)
        dot((x - face * 1.8, y - 2.4), 5.6, hair)
        line([(x - face * 3, y - 3), (x + face * 4, y - 4)], 4, hair)
        dot((x + face * 4, y), 0.74, ink)
        line([shoulder, elbow, hand], 5.1, skin)
        line([shoulder, at(shoulder, elbow, 0.32)], 6.7, trim)
        dot(hand, 2.9, skin)
        if lift:
            gear(hand)

    def has(text):
        return text in name

    seated = has("seated") or pose in (
        "machinerow",
        "seatedrow",
        "pulldown",
        "machinepress",
        "pec",
        "extension",
        "abductor",
        "seatedcalf",
        "reversepec",
        "wrist",
    )
    one = has("single") or has("alternating")
    close = has("close") or has("neutral") or has("squeeze")
    wide = has("wide")
    incline = has("incline")
    knees = has("kneeling")
    reverse = has("reverse") or has("underhand")
    p = pose
    push(
        '<svg xmlns="http://www.w3.org/2000/svg" width="160" height="160" viewBox="0 0 100 100"><defs><clipPath id="c"><circle cx="50" cy="50" r="50"/></clipPath></defs><g clip-path="url(#c)" stroke-linecap="round" stroke-linejoin="round">'
    )
    dot((50, 50), 50, bg)
    push(f'<ellipse cx="50" cy="82" rx="29" ry="2.4" fill="{trim}" opacity=".15"/>')
    if kit == "smith":
        for x in [28, 36]:
            line([(x, 19), (x, 78)], 2, metal)
        line([(23, 79), (45, 79)], 3.8)
    if p in ("press", "flybench", "pullover", "skull"):
        rise = (
            -10
            if has("decline")
            else (9 if has("15°") else 23 if has("45°") else 17)
            if incline
            else 0
        )
        y = 69 if has("floor") else (55 if rise >= 0 else 49)
        h = (22, y - 10 - rise)
        s = (33, y - 7 - 0.7 * rise)
        if not has("floor"):
            for x in (29, 56):
                line([(x, 79), (x, y + 1)], 3.5, metal)
            line([(17, y + 1 - rise), (50, y + 1), (63, y + 1)], 5.5)
        e = (35 + (4 if close else -4 if wide else 0), s[1] - 12)
        hand = (36 if close else 30 if wide else 33, e[1] - 13)
        if has("paused"):
            e, hand = (44, s[1] + 6), (39, s[1] - 8)
        if reverse:
            e, hand = (45, s[1] - 5), (36, s[1] - 16)
        if p == "skull":
            e, hand = (31, s[1] - 15), (18, s[1] - 12)
        if p == "pullover":
            e, hand = (19, s[1] - 10), (10, s[1] + 1)
        if p == "flybench":
            e, hand = (40, s[1] - 12), (53, s[1] - 19)
        if kit == "cable":
            line([hand, (72, 78)], 1.8, metal)
            plate((72, 78), 5)
        if has("neutral"):
            e, hand = (40, 33), (41, 19)
        if has("squeeze"):
            e, hand = (46, 39), (40, 26)
        if has("alternating"):
            gear((48, 36))
        athlete(
            h,
            s,
            (56, y - 6),
            (74, y - 6 if y < 60 else 55),
            (78, 78),
            e,
            hand,
            arm2=((47, s[1] - 6), (48, 36)) if has("alternating") else None,
            lift=True,
        )
        if not one and kit in ("db", "kb") and p == "press":
            gear((hand[0] + 14, hand[1] + 2))
    elif p in (
        "squat",
        "split",
        "step",
        "pistol",
        "cossack",
        "wall",
        "thruster",
        "hack",
        "legpress",
        "clean",
        "snatch",
        "jerk",
    ):
        if p == "legpress":
            line([(17, 45), (28, 73), (56, 73)], 6)
            line([(54, 67), (85, 25)], 3, metal)
            line([(60, 23), (83, 45)], 6)
            plate((77, 31), 7)
            k = (
                (54, 49)
                if has("horizontal")
                else (44, 44)
                if has("high-foot")
                else (42, 49)
            )
            if has("calf"):
                k = (52, 54)
            if has("narrow"):
                k = (47, 44)
            athlete(
                (22, 33),
                (25, 44),
                (35, 66),
                k,
                (68, 36),
                (39, 55),
                (48, 66),
                leg2=None if one else ((51, 50), (73, 40)),
            )
        else:
            front = (
                has("front")
                or has("goblet")
                or has("zercher")
                or kit == "land"
                or kit == "sand"
            )
            y = (
                51
                if p == "step"
                else 62
                if has("paused") or has("squat clean")
                else 47
                if p in ("clean", "jerk")
                else 54
                if has("jump") or has("hang")
                else 59
            )
            hip = (39, y)
            s = (41 if front or p in ("split", "wall") else 47, y - 22)
            h = (s[0] + 2, s[1] - 11)
            far = ((35, 64), (28, 78))
            k, f = (61, 57), (55, 78)
            if p == "split":
                far = (
                    ((31, 70), (15, 58))
                    if has("bulgarian")
                    else ((34, 70), (18, 76))
                    if reverse
                    else ((27, 69), (17, 78))
                )
                if has("bulgarian"):
                    bench(63, 10, 23)
                if has("walking"):
                    k, f = (65, 58), (70, 77)
                if has("stationary"):
                    far = ((28, 70), (25, 77))
                if has("curtsy"):
                    far = ((33, 68), (47, 75))
            if p == "cossack" or has("sumo"):
                far = ((30, 69), (14, 75))
            if p == "pistol":
                far = ((63, 54), (82, 48))
            if p == "step":
                far = ((37, 67), (33, 78))
                k, f = (61, 49), (63, 63)
                rect(52, 66, 26, 15, metal)
            if p == "wall":
                line([(32, 22), (32, 79)], 4, metal)
                s, h = (39, 36), (40, 24)
            if p == "hack":
                line([(17, 25), (43, 80)], 6, metal)
                s, h = (31, 36), (33, 24)
            if has("box") or has("chair"):
                bench(66, 20, 43)
            if has("heel"):
                rect(49, 78, 12, 5, metal)
            if kit == "band":
                line([far[0], k], 3, trim)
            if kit == "pack":
                rect(27, 31, 12, 20, metal, 5)
            if has("jump"):
                k, f = (58, 61), (52, 72)
                far = ((36, 62), (25, 70))
            hand = (s[0] - 4, s[1] - 2)
            e = (s[0] + 5, s[1] + 12)
            if has("low-bar"):
                hand = (41, 42)
            if front or p == "clean":
                hand = (s[0] + 5, s[1])
                e = (s[0] + 14, s[1] + 5)
            if kit == "body" or kit == "bench" or kit == "band" or kit == "pack":
                e, hand = (57, 38), (71, 35)
            if kit == "db" and not front:
                e, hand = (44, 50), (47, 65)
            if p in ("thruster", "jerk", "snatch") or has("overhead"):
                h, s, hip = (47, 21), (45, 32), (43, 53)
                e, hand = (57, 24), (55, 13)
                if p == "jerk":
                    far = ((30, 63), (16, 75))
            if has("zercher"):
                hand = (48, 46)
                e = (43, 49)
            if has("cossack"):
                s = (51, 39)
                h = (55, 28)
                far = ((27, 62), (10, 63))
            if has("lateral lunge"):
                k = (68, 57)
                f = (74, 77)
                hip = (45, 55)
            if has("front squat") and kit in ("kb", "db"):
                hand = (50, 34)
                e = (55, 44)
            if has("double") and kit in ("db", "kb"):
                gear((s[0] - 10, hand[1] + 2))
            if has("squat snatch") or has("overhead squat"):
                hip = (42, 61)
                s = (45, 42)
                h = (47, 31)
                e = (53, 29)
                hand = (53, 18)
            if has("hang snatch") or has("hang power clean"):
                hip = (41, 50)
                k = (56, 62)
                f = (48, 79)
            if has("from floor"):
                hip = (45, 52)
                s = (44, 32)
                h = (46, 21)
                hand = (51, 34)
                e = (59, 39)
            if has("snatch") and kit == "bb":
                hand = (62, 20)
                e = (56, 29)
                far = ((27, 57), (16, 75))
            if has("split jerk"):
                k = (63, 59)
                f = (69, 77)
            if has("pendulum"):
                line([(32, 32), (74, 18), (80, 58)], 4, metal)
            if has("safety"):
                line([(40, 32), (57, 34), (59, 49)], 3)
            if has("tibialis"):
                k = (48, 60)
                f = (60, 76)
                hip = (40, 48)
            if kit == "land":
                line([hand, (85, 78)], 4, metal)
            if has("belt"):
                line([hip, (40, 74)], 3)
                plate((40, 73))
            athlete(
                h,
                s,
                hip,
                k,
                f,
                e,
                hand,
                leg2=far,
                lift=kit not in ("machine", "body", "bench", "band", "pack"),
            )
            if p == "hack":
                plate((24, 40), 9)
    elif p in (
        "hinge",
        "row",
        "seal",
        "spider",
        "singledead",
        "dead",
        "kickback",
        "reverse",
        "swing",
        "donkey",
        "reversehyper",
    ):
        y = 50 if p == "dead" else 52
        hip = (33, y)
        shoulder = (55, 34) if p == "dead" else (56, 41)
        k = (42, 63)
        foot = (37, 78)
        elbow, hand = (49, 53), (50, 66)
        other = ((32, 64), (27, 77))
        if p == "dead":
            hand = (51, 68) if has("romanian") or has("rack") else (52, 75)
            elbow = (54, 54)
            shoulder = (56, 38)
            if has("stiff"):
                k = (35, 64)
            if has("high-handle") or has("snatch"):
                hand = (48, 63)
            if has("sumo"):
                other = ((25, 60), (20, 78))
            if has("deficit"):
                rect(26, 77, 18, 6, metal)
            if has("paused"):
                hand = (55, 65)
            if has("rack"):
                line([(55, 66), (73, 66), (73, 77)], 4, metal)
        if p == "singledead":
            shoulder = (57, 45)
            other = ((18, 43), (8, 34))
        if p == "hinge" and kit in ("bb", "band"):
            elbow, hand = (43, 52), (51, 39)
        if p == "swing":
            elbow, hand = (63, 39), (77, 40)
        if p in ("seal", "spider") or has("chest-supported"):
            line([(22, 63), (57, 45)], 6)
            line([(34, 63), (35, 78)], 4)
        if p in ("row", "seal"):
            elbow, hand = (41, 38), (48, 52)
            if reverse:
                elbow, hand = (40, 40), (51, 54)
            if has("pendlay"):
                shoulder = (58, 49)
                elbow, hand = (44, 46), (48, 59)
            if has("standing"):
                shoulder = (46, 29)
                elbow, hand = (42, 42), (56, 40)
            if has("bench-supported"):
                bench(63, 37, 75)
                other = ((51, 60), (31, 60))
        if p in ("reverse", "kickback"):
            elbow, hand = (43, 37), (30, 21 if p == "reverse" else 35)
        if kit == "cable":
            rail()
            line([hand, (82, 67)], 1.8)
        if kit == "land":
            line([hand, (81, 75)], 3, metal)
        if kit == "band":
            line([hand, foot], 2, jersey)
        if kit == "pack":
            rect(41, 51, 13, 19, metal, 4)
        if kit == "bench" and p == "hinge":
            line([(20, 76), (48, 49)], 5, metal)
            k, foot = (24, 62), (16, 71)
        if p == "reversehyper":
            bench(59, 35, 69)
            other = None
            k, foot = (20, 42), (9, 29)
        if p == "donkey":
            line([(24, 22), (32, 43)], 6)
            plate((23, 23))
            elbow, hand = (66, 54), (72, 65)
        if has("weighted"):
            plate((53, 49))
        if has("meadows"):
            elbow, hand = (44, 33), (54, 46)
        if has("double"):
            gear((hand[0] + 14, hand[1] + 3))
        if kit == "trap":
            line([(23, hand[1]), (65, hand[1])], 3, metal)
            plate((25, hand[1]))
        if has("snatch"):
            elbow = (63, 51)
            hand = (64, 70)
        athlete(
            (shoulder[0] + 8, shoulder[1] - 8),
            shoulder,
            hip,
            k,
            foot,
            elbow,
            hand,
            leg2=other,
            lift=kit not in ("machine", "bench", "pack", "cable", "band"),
        )
        if p == "swing" and not one:
            line([shoulder, (64, 34), hand], 3, dusk)
    elif p in (
        "pushup",
        "pike",
        "plank",
        "renegade",
        "bird",
        "bear",
        "climber",
        "hydrant",
        "donkeykick",
        "tricep",
        "burpee",
        "inchworm",
    ):
        y = 44 if has("feet-elevated") else 71
        h = (78, 45)
        s = (67, 52)
        hip = (44, 59)
        k = (29, 65)
        foot = (14, y)
        elbow = (66, 65)
        hand = (70, 78)
        other = None
        far = None
        if has("incline") or has("wall"):
            h, s, hip = (75, 25), (65, 34), (43, 51)
            elbow, hand = (76, 44), (80, 53)
            bench(55, 75, 88)
        if y == 44:
            hip, k = (44, 50), (29, 48)
            bench(48, 10, 26)
        if knees:
            k, foot = (34, 76), (15, 66)
        if (
            has("wide")
            or has("diamond")
            or has("close")
            or has("hand-release")
            or p == "burpee"
        ):
            s, h = (65, 63), (76, 57)
            elbow, hand = (54, 69), (67, 78)
        if has("clapping"):
            elbow, hand = (62, 66), (73, 68)
        if has("archer"):
            far = ((57, 66), (39, 77))
        if p == "pike" or p == "inchworm":
            hip, k = (44, 27), (29, 49)
            s, h = (66, 51), (69, 62)
        if kit == "pack":
            rect(38, 41, 20, 12, metal, 3)
        if kit == "band":
            line([hand, (57, 47), (40, 57)], 2.4, jersey)
        if kit == "plate":
            line([(42, 49), (58, 45)], 5)
        if kit == "rings":
            line([hand, (70, 22)], 2, metal)
            ring((70, 72), 6)
        if p == "renegade":
            far = ((52, 51), (55, 66))
            gear(far[1])
            hand = (69, 71)
        if p == "plank" and (has("forearm") or has("up-down")) or p == "tricep":
            elbow, hand = (65, 76), (80, 76)
            h, s = (79, 47), (67, 53)
        if has("shoulder tap"):
            far = ((57, 64), (65, 54))
        if p in ("bird", "hydrant", "donkeykick", "bear", "climber"):
            hip, k, foot = (42, 51), (42, 74), (24, 76)
            if p == "bird":
                other = ((26, 48), (11, 46))
                far = ((78, 43), (89, 37))
            if p == "hydrant":
                other = ((33, 35), (21, 42))
            if p == "donkeykick":
                other = ((23, 44), (24, 26))
            if p == "bear":
                k, foot = (51, 67), (32, 76)
                other = ((28, 57), (13, 73))
            if p == "climber":
                k, foot = (26, 64), (12, 76)
                other = ((60, 68), (42, 76))
        if has("diamond"):
            elbow, hand = (55, 72), (57, 77)
        if has("close-grip"):
            elbow, hand = (52, 62), (56, 75)
        if has("hand-release"):
            elbow, hand = (56, 73), (69, 70)
        if has("single-arm"):
            far = ((55, 41), (48, 49))
        if has("wall"):
            line([(82, 22), (82, 78)], 5, metal)
        if has("up-down"):
            far = ((53, 63), (52, 77))
        if has("cross-body"):
            other = ((56, 59), (45, 70))
        if has("step-back"):
            other = ((51, 72), (36, 76))
        if has("full burpee"):
            h, s = (78, 61), (67, 70)
        athlete(
            h, s, hip, k, foot, elbow, hand, leg2=other, arm2=far, lift=p == "renegade"
        )
    elif p in (
        "crunch",
        "bridge",
        "thrust",
        "situp",
        "legraise",
        "bikecrunch",
        "flutter",
        "deadbug",
        "twist",
        "side",
        "clam",
        "vup",
        "hollow",
        "crab",
        "ballcurl",
        "superman",
        "rollout",
        "getup",
    ):
        h, s, hip = (18, 58), (28, 68), (51, 74)
        k, f = (65, 54), (80, 77)
        e, hand = (38, 53), (23, 57)
        other = None
        if p in ("thrust", "bridge", "crab"):
            h, s, hip = (18, 43), (29, 51), (53, 56)
            if p == "thrust":
                bench(59, 16, 37)
            elif p == "bridge":
                h, s = (16, 68), (29, 72)
            k, f = (71, 58), (74, 78)
            e, hand = (42, 57), (53, 55)
            if one:
                other = ((61, 39), (72, 23))
            if p == "crab":
                e, hand = (24, 65), (16, 76)
            if kit == "machine":
                line([hip, (78, 43)], 4, metal)
                plate(hip)
        if p == "crunch" and kit in ("machine", "cable"):
            h, s, hip = (62, 38), (51, 36), (37, 58)
            k, f = (57, 70), (36, 77)
            e, hand = (65, 54), (61, 32)
            if kit == "cable":
                rail()
                line([hand, (76, 22)], 2)
            else:
                bench(65, 20, 54)
        if p in ("situp", "twist", "vup", "getup"):
            h, s = (31, 32), (34, 44)
            e, hand = (46, 46), (57, 48)
            if p == "vup":
                k, f = (64, 51), (74, 31)
                e, hand = (47, 44), (66, 40)
            if p == "getup":
                e, hand = (33, 28), (34, 14)
                k, f = (67, 74), (84, 70)
                other = ((58, 55), (69, 75))
        if p in (
            "deadbug",
            "bikecrunch",
            "flutter",
            "legraise",
            "hollow",
            "ballcurl",
        ) or has("reverse"):
            k, f = (63, 54), (74, 34)
            e, hand = (36, 74), (48, 75)
            if p in ("deadbug", "bikecrunch"):
                f = (82, 54)
                k = (59, 54)
                other = ((70, 66), (88, 56))
                e, hand = (31, 50), (31, 35)
            if p == "bikecrunch":
                h, s = (26, 49), (32, 59)
                e, hand = (46, 53), (29, 49)
            if p in ("flutter", "hollow"):
                k, f = (68, 62), (85, 54)
                other = ((66, 71), (85, 68)) if p == "flutter" else None
            if p == "ballcurl":
                hip, k, f = (49, 58), (62, 53), (77, 55)
                if kit == "ball":
                    dot((76, 69), 12, jersey)
                else:
                    line([(69, 66), (84, 66)], 4, trim)
        if p in ("side", "clam", "superman"):
            h, s, hip = (24, 36), (31, 45), (52, 57)
            k, f = (71, 67), (84, 76)
            e, hand = (31, 73), (20, 75)
            if has("straight"):
                e, hand = (29, 60), (27, 76)
            if p == "clam":
                h, s, hip = (18, 58), (29, 63), (50, 74)
                k, f = (68, 51), (81, 72)
                other = ((66, 74), (81, 72))
            if p == "superman":
                h, s, hip = (72, 49), (64, 57), (45, 63)
                k, f = (28, 58), (14, 48)
                e, hand = (77, 48), (88, 42)
            if kit == "bench":
                f = (81, 53)
                bench(57, 74, 86)
        if kit == "band":
            line([k, (60, 73)], 3.2, jersey)
        if has("heel tap"):
            f = (75, 73)
        if has("hip dip"):
            hip = (52, 64)
        if has("reverse floor"):
            k, f = (54, 46), (72, 43)
        if has("russian"):
            hand = (51, 61)
            e = (42, 59)
        if has("hollow body rock"):
            h, s, hip = (20, 45), (31, 56), (52, 68)
        if p == "rollout":
            h, s, hip, k, f, e, hand = (
                (57, 50),
                (48, 54),
                (27, 54),
                (34, 76),
                (16, 76),
                (63, 62),
                (78, 70),
            )
            if kit == "ball":
                dot((76, 64), 16, trim)
                hand = (77, 51)
            else:
                plate(hand, 9)
        if kit == "ball" and p == "crunch":
            dot((41, 66), 15, trim)
        athlete(
            h,
            s,
            hip,
            k,
            f,
            e,
            hand,
            leg2=other,
            lift=kit in ("db", "bb", "plate", "kb") or p == "twist" and kit == "ball",
        )
    elif p in (
        "hang",
        "hangen",
        "pullup",
        "inverted",
        "muscleup",
        "dip",
        "lsit",
        "handstand",
        "rack",
    ):
        y = 17
        if p in ("dip", "lsit", "muscleup") or kit == "parallel":
            y = 52
            for x in (32, 63):
                line([(x, y), (x, 78)], 3, metal)
        if kit == "rings":
            for x in (32, 63):
                line([(x, 8), (x, y)], 2, metal)
                ring((x, y + 2), 5)
        else:
            line([(19, y), (79, y)], 4)
        s, hip, k, f = (48, 39), (48, 59), (50, 72), (40, 82)
        elbow, hand = (34, 34), (32, 17)
        if p == "pullup":
            if not has("scapular") and not has("eccentric"):
                s, hip, k, f = (49, 29), (49, 50), (54, 67), (41, 76)
                elbow = (32, 41)
            hand = (24 if wide else 40 if close or has("chin") else 32, 17)
            if has("chest-to"):
                s = (47, 21)
        if p == "hangen":
            k, f = (67, 52), (83, 45)
            if has("knee"):
                f = (68, 69)
            if has("toes"):
                k, f = (57, 36), (59, 18)
        arm2 = ((96 - elbow[0], elbow[1]), (96 - hand[0], hand[1]))
        if kit == "machine":
            line([(25, 78), (25, 66), (60, 66)], 4, metal)
        if kit == "band":
            line([(27, 17), k, (43, 18)], 2, jersey)
        if has("weighted"):
            plate((50, 63))
        if p in ("dip", "lsit", "muscleup") or kit == "parallel":
            s, hip, k, f = (50, 28), (43, 51), (49, 68), (34, 76)
            if p == "lsit" or kit == "parallel" and p == "hangen":
                k, f = (61, 53), (81, 54 if p == "lsit" else 68)
            elbow, hand = (32, 37), (40, 52)
            arm2 = None
            if has("leaning"):
                s = (57, 33)
            if kit == "bench":
                bench(53, 17, 37)
                k, f = (65, 63), (82, 78)
        if p in ("inverted", "rack"):
            s, hip, k, f = (33, 42), (51, 56), (66, 67), (81, 76)
            elbow, hand = (26, 29), (38, 17)
            arm2 = None
            if has("elevated"):
                k, f = (67, 54), (79, 50)
                bench(54, 71, 84)
        head = (s[0] + 1, s[1] - 11)
        if p == "handstand":
            head, s, hip, k, f = (43, 67), (46, 55), (49, 37), (53, 23), (57, 11)
            elbow, hand, arm2 = (37, 65), (46, 77), None
            line([(63, 14), (63, 77)], 4, metal)
        if has("neutral"):
            arm2 = ((64, 41), (64, 18))
            elbow, hand = (33, 39), (33, 18)
        if has("close-grip"):
            arm2 = ((64, 39), (54, 18))
            hand = (43, 18)
        if has("eccentric"):
            s = (49, 34)
            head = (49, 23)
            elbow = (30, 44)
        if has("scapular"):
            elbow = (36, 28)
            arm2 = ((57, 28), (64, 17))
        if has("assisted chin"):
            f = (55, 77)
            hand = (42, 17)
        if has("rack"):
            elbow, hand = (29, 28), (31, 17)
            s = (30, 32)
            head = (29, 21)
        if has("biceps"):
            elbow, hand = (44, 34), (49, 17)
        if has("seated machine"):
            bench(62, 30, 56)
            k, f = (62, 56), (65, 78)
        if has("handstand hold"):
            elbow = (44, 65)
        athlete(head, s, hip, k, f, elbow, hand, arm2=None if one else arm2)
    elif p in (
        "bike",
        "cycle",
        "erg",
        "ski",
        "elliptical",
        "swim",
        "treadwater",
        "walk",
        "hike",
        "jog",
        "run",
        "sprint",
        "stairs",
        "jump",
        "jack",
        "box",
        "skate",
        "hop",
        "boxjump",
        "tuck",
        "broad",
        "highknees",
        "sled",
        "drag",
        "waves",
        "throw",
        "slam",
        "step",
    ):
        run = p in ("run", "sprint", "jog", "skate", "hop", "highknees", "stairs")
        h, s, hip = (54, 19), (49, 30), (42, 52)
        k, f = (60, 61), (73, 77)
        other = ((37, 65), (23, 75))
        e, hand = (40, 43), (25, 49)
        arm = ((62, 44), (77, 41))
        if run:
            k, f = (62, 50 if p == "highknees" else 57), (56, 77)
            other = ((34, 66), (17, 59) if p != "stairs" else (23, 76))
            e, hand = (33, 43), (22, 36)
            arm = ((61, 42), (73, 28))
            if p == "sprint":
                s, h = (56, 30), (63, 21)
            if p == "jog":
                f = (45, 77)
                other = ((41, 65), (27, 54))
            if p == "skate":
                s, h = (61, 39), (70, 31)
                other = ((25, 60), (12, 67))
        if p in ("bike", "cycle", "elliptical"):
            for x in (24, 75):
                ring((x, 66), 13, metal, 3)
            line([(24, 66), (48, 69), (73, 41), (34, 48), (24, 66)], 3.5, ink)
            line([(34, 48), (48, 69)], 3, metal)
            if p == "bike":
                line([(16, 80), (84, 80)], 4, ink)
            hip, s, h = (35, 46), (51, 27), (59, 18)
            k, f = (55, 49), (49, 67)
            other = ((46, 60), (39, 73))
            e, hand, arm = (62, 38), (72, 40), None
            if has("recumbent"):
                s, h = (27, 28), (29, 17)
                k, f = (58, 44), (64, 60)
            if p == "elliptical":
                line([(67, 74), (72, 24)], 4, metal)
                e, hand = (61, 42), (73, 31)
        if p == "erg":
            line([(12, 75), (82, 75)], 4)
            dot((80, 60), 12, metal)
            dot((80, 60), 7)
            hip, s, h = (32, 66), (29, 41), (29, 30)
            e, hand, k, f, other, arm = (
                (42, 49),
                (57, 47),
                (52, 58),
                (69, 70),
                None,
                None,
            )
            line([hand, (80, 59)], 2)
        if p == "ski":
            rail()
            hand, e, arm = (57, 55), (62, 40), None
            line([hand, (76, 21)], 2)
        if p in ("swim", "treadwater"):
            hip, s, h, k, f = (46, 58), (67, 52), (77, 45), (26, 54), (12, 48)
            e, hand, other, arm = (51, 30), (35, 43), None, None
            if has("backstroke"):
                e, hand = (71, 34), (81, 24)
            if has("breaststroke"):
                e, hand = (81, 54), (91, 53)
            if has("butterfly"):
                e, hand = (60, 30), (79, 28)
            if p == "treadwater":
                s, h, hip = (51, 49), (51, 37), (51, 71)
                e, hand = (33, 47), (21, 55)
        if p in ("jump", "jack", "slam", "throw", "tuck", "boxjump", "broad"):
            h, s, hip = (49, 21), (49, 33), (48, 53)
            e, hand = (30, 43), (21, 43)
            arm = ((64, 44), (78, 43))
            if p == "jump":
                push(
                    '<path d="M21 43 Q-2 89 50 85 T78 43" fill="none" stroke="#223356" stroke-width="2"/>'
                )
                k, f, other = (52, 65), (51, 74), ((43, 64), (41, 74))
            if p == "jack":
                e, hand, arm = (32, 28), (24, 14), ((66, 29), (75, 14))
            if p in ("slam", "throw"):
                e, hand, arm = (63, 24), (58, 14), None
                if p == "throw":
                    e, hand = (62, 40), (76, 33)
                gear(hand)
            if p in ("tuck", "boxjump", "broad"):
                k, f, other = (65, 44), (58, 62), None
                if p == "boxjump":
                    rect(53, 66, 29, 18, metal, 2)
                if p == "broad":
                    f = (82, 56)
        if p == "box":
            if kit == "bag":
                rect(76, 19, 14, 47, trim, 6)
            e, hand, arm = (46, 43), (58, 32), ((64, 33), (79, 34))
            dot(hand, 5.3, trim)
            dot((79, 34), 6, trim)
        if p in ("drag", "sled", "waves"):
            arm = None
            if p == "sled":
                line([(56, 76), (89, 76)], 5)
                line([(70, 76), (66, 36)], 4)
                rect(72, 64, 12, 10, metal)
                h, s, hip, k, f = (52, 26), (45, 36), (31, 55), (48, 61), (45, 77)
                other = ((22, 64), (14, 73))
                e, hand = (57, 40), (66, 43)
                if has("low"):
                    e, hand = (56, 49), (68, 59)
            if p == "drag":
                line([(11, 70), (31, 70)], 5)
                line([(20, 70), hand], 2.5)
            if p == "waves":
                e, hand = (57, 46), (68, 36)
                for i in (0, 12):
                    push(
                        f'<path d="M65 {35 + i} q8 20 13 9 t15 18" fill="none" stroke="{ink}" stroke-width="3"/>'
                    )
        if p == "stairs":
            line([(49, 79), (49, 70), (77, 70), (77, 54), (90, 54)], 5, metal)
        if kit == "tread":
            line([(16, 80), (79, 80), (84, 36), (76, 36)], 4, metal)
        if p == "hike":
            rect(29, 24, 14, 23, trim, 5)
            line([(77, 37), (72, 76)], 2.3)
        if has("uphill") or has("incline"):
            line([(14, 86), (85, 70)], 3.2, metal)
        if has("shuttle"):
            line([(13, 68), (20, 55), (26, 68), (13, 68)], 3, trim)
        if has("air bike"):
            for dx, dy in ((0, 10), (10, 0), (7, 7), (7, -7)):
                line([(75 - dx, 66 - dy), (75 + dx, 66 + dy)], 2.5, metal)
        if has("mountain bike"):
            line([(13, 81), (36, 83), (55, 75), (85, 82)], 3, trim)
        if has("easy"):
            s, h = (39, 27), (43, 16) if p == "bike" else (39, 15)
        if p == "erg" and has("easy"):
            s, h = (41, 42), (45, 31)
        if has("interval") or has("tempo") or has("sprints"):
            for dx, dy in ((21, 38), (18, 46), (21, 54)):
                line([(dx - 10, dy), (dx, dy)], 2.4, trim)
        if has("run-walk"):
            k = (56, 64)
            f = (63, 73)
        if p == "hop":
            other = ((40, 63), (45, 61))
        if has("double-under"):
            line([(30, 88), (71, 88)], 2, trim)
        if has("double-arm"):
            hand = (65, 23)
            e = (50, 36)
            arm = ((59, 27), (65, 36))
        if has("alternating-foot"):
            other = ((36, 60), (25, 60))
        if has("low-impact"):
            f = (56, 79)
            other = ((31, 66), (20, 73))
        if has("marching"):
            k = (60, 52)
            f = (58, 68)
            other = ((40, 66), (39, 79))
        if has("butt kick"):
            other = ((46, 65), (28, 51))
            e, hand = (55, 43), (70, 46)
        if p == "stairs" and kit == "stairs":
            line([(77, 62), (77, 26), (60, 26)], 3, metal)
        if has("harness"):
            line([(21, 69), s], 3, trim)
        if kit == "pack":
            line([(36, 27), (44, 44)], 5, ink)
        athlete(h, s, hip, k, f, e, hand, arm2=arm, leg2=other)
        if p in ("swim", "treadwater"):
            for y in (57, 66, 75):
                push(
                    f'<path d="M10 {y} q10 -8 20 0 t20 0 t20 0 t20 0" fill="none" stroke="{trim}" stroke-width="4"/>'
                )
    else:
        hip = (40, 54)
        s = (41, 31)
        h = (42, 19)
        k, f = (47, 66), (53, 78)
        other = ((35, 65), (31, 78))
        e, hand = (43, 48), (57, 45)
        far = None
        if seated or knees or p in ("inclcurl", "preacher", "nordic"):
            k, f = (61, 55), (63, 77)
            other = None
            if knees or p == "nordic":
                k, f = (45, 76), (25, 77)
                s, h = (51, 33), (55, 22)
            else:
                bench(61, 27, 50)
        if kit == "cable":
            rail()
        if p in ("overhead", "land", "tri", "halo"):
            e, hand = (55, 29), (55, 13)
            if p == "tri":
                e, hand = (30, 18), (22, 32)
            if p == "halo":
                e, hand = (63, 27), (55, 21)
            if p == "land":
                e, hand = (53, 37), (64, 22)
                line([hand, (87, 75)], 4, metal)
            if has("arnold"):
                e, hand = (55, 44), (51, 29)
            if has("push press"):
                k, f = (56, 63), (47, 77)
            if has("z press"):
                k, f = (61, 55), (81, 55)
        if p in (
            "lateral",
            "front",
            "reversepec",
            "pec",
            "fly",
            "abduction",
            "abductor",
            "rotate",
            "lateralwalk",
        ):
            e, hand = (60, 32), (77, 30)
            if p in ("reversepec", "pec", "fly", "lateral"):
                far = ((25, 33), (13, 31))
                if has("low-to"):
                    hand = (73, 19)
                if has("high-to"):
                    hand = (74, 48)
            if p in ("abduction", "abductor", "lateralwalk"):
                e, hand = (52, 42), (41, 51)
                k, f = (60, 59), (75, 65)
                if has("adduction"):
                    f = (27, 72)
                if p == "abductor":
                    other = ((27, 63), (21, 78))
                    line([(21, 61), (62, 61)], 2)
                if kit == "band":
                    line([(33, 67), k], 3, trim)
            if p == "rotate":
                e, hand = (47, 48), (66, 45 if has("external") else 36)
        if p in ("high", "upright", "shrug", "carry", "yoke", "calf", "seatedcalf"):
            e, hand = (45, 46), (48, 62)
            if p in ("upright", "high"):
                e, hand = (58, 25), (48, 34)
            if p == "carry" and has("overhead"):
                e, hand = (56, 29), (53, 13)
            if has("front rack") or has("bear-hug"):
                e, hand = (55, 46), (48, 33)
            if p == "carry" and has("walk"):
                f = (64, 77)
                other = ((35, 65), (21, 73))
            if p == "yoke":
                for x in (22, 71):
                    line([(x, 26), (x, 72)], 4)
                    plate((x, 70))
                line([(22, 26), (71, 26)], 4)
            if p in ("calf", "seatedcalf"):
                f = (58, 74)
                rect(52, 78, 17, 5, metal)
        if p in ("curl", "inclcurl", "preacher", "wrist"):
            e, hand = (44, 48), (55, 32)
            if p == "preacher":
                e, hand = (57, 48), (62, 31)
                line([(45, 40), (66, 58)], 6)
            if p == "inclcurl":
                s, h = (29, 32), (26, 20)
                e, hand = (32, 48), (47, 39)
                line([(22, 35), (34, 59)], 5)
            if p == "wrist":
                e, hand = (51, 51), (67, 50)
            if has("hammer") or reverse:
                e, hand = (49, 47), (63, 37)
            if has("cross-body"):
                hand = (36, 34)
        if p in ("machinepress", "standingpress", "pallof", "chop"):
            e, hand = (58, 37), (73, 33)
        if p == "chop":
            hand = (68, 19) if has("low-to") else (67, 56)
        if p in ("machinerow", "seatedrow", "pushdown", "straight", "pulldown", "face"):
            e, hand = (34, 44), (54, 42)
            if p == "seatedrow":
                k, f = (59, 51), (77, 64)
                if wide:
                    hand = (59, 36)
                if reverse:
                    hand = (57, 49)
            if p == "pulldown":
                line([(84, 23), (49, 16)], 3, metal)
                e, hand = (60, 44), (57, 28)
                if wide:
                    e, hand = (68, 38), (65, 22)
                if close:
                    e, hand = (49, 43), (50, 27)
            if p == "face":
                e, hand = (28, 39), (50, 26)
            if p == "pushdown":
                e, hand = (42, 48), (56, 61)
            if p == "straight":
                e, hand = (56, 44), (63, 55)
        if p in ("glute", "legcurl", "extension", "nordic"):
            if p == "glute":
                k, f = (25, 54), (13, 50)
                s, h = (55, 39), (64, 32)
                e, hand = (65, 49), (80, 47)
            if p == "extension":
                k, f = (60, 58), (80, 54)
                dot((77, 55), 5)
            if p == "legcurl":
                if has("lying") or has("prone"):
                    bench(57, 25, 73)
                    h, s, hip, k, f, e, hand = (
                        (78, 39),
                        (68, 47),
                        (42, 48),
                        (23, 48),
                        (19, 27),
                        (65, 65),
                        (79, 62),
                    )
                else:
                    k, f = (57, 55), (42, 72)
                dot(f, 5, metal)
            if p == "nordic":
                hip, s, h = (52, 57), (65, 40), (73, 32)
                line([(18, 78), (25, 68)], 4)
        if p in ("windmill", "bend"):
            s, h = (55, 41), (64, 35)
            e, hand = (60, 58), (55, 72)
        if p == "windmill":
            far = ((50, 28), (48, 15))
            gear(far[1])
        if kit in ("cable", "band"):
            start = (50, 78) if kit == "band" else (76, 21)
            if kit == "cable" and p in (
                "curl",
                "lateral",
                "front",
                "seatedrow",
                "overhead",
                "glute",
                "abduction",
            ):
                start = (81, 72)
            line([start, f if p in ("abduction", "glute") else hand], 2, metal)
        if p == "preacher" and has("concentration"):
            e, hand = (50, 48), (54, 31)
        if p == "curl":
            if has("wide"):
                hand = (67, 41)
            if has("close"):
                hand = (46, 31)
            if has("drag"):
                e, hand = (33, 45), (48, 42)
            if has("zottman"):
                e, hand = (42, 48), (60, 48)
            if has("bayesian"):
                line([(12, 67), (34, 50)], 2, metal)
                e, hand = (34, 50), (44, 40)
            if has("high cable"):
                e, hand = (61, 33), (54, 22)
                far = ((23, 33), (30, 22))
        if p == "machinepress":
            if incline:
                hand = (67, 17)
                e = (58, 28)
            if has("decline"):
                hand = (68, 50)
                e = (54, 45)
            if one:
                hand = (60, 37)
                e = (48, 36)
        if has("single-leg"):
            other = None
        if has("single-leg lying"):
            line([(40, 45), (22, 42), (14, 36)], 4, dusk)
        if has("single-leg machine leg"):
            line([(58, 55), (57, 75)], 5, dusk)
        if has("high row"):
            hand = (55, 31)
        if has("low row"):
            hand = (58, 48)
        if p == "overhead" and not one and kit in ("kb", "db"):
            gear((30, 17))
            far = ((26, 31), (30, 17))
        if has("push jerk"):
            k, f = (58, 65), (53, 78)
        if p == "land" and has("two-hand"):
            hand = (55, 27)
        if p == "tri" and one:
            elbow = (26, 20)
            e, hand = (48, 17), (33, 16)
        if p == "pec":
            e, hand = (53, 40), (68, 44)
        if p == "high":
            e, hand = (62, 24), (54, 36)
        if p == "seatedrow" and one:
            e, hand = (42, 50), (61, 47)
        if p == "pulldown" and has("neutral"):
            e, hand = (54, 38), (54, 22)
        if has("single-arm cable chest"):
            other = ((30, 63), (16, 72))
            hand = (70, 42)
        if p == "fly" and kit == "band":
            e, hand = (56, 41), (74, 35)
        if has("behind-the-back"):
            line([(26, 70), hand], 2, metal)
        if has("monster"):
            k, f = (58, 68), (65, 76)
        if kit == "ghd":
            bench(68, 22, 50)
            dot((39, 62), 7)
        if kit == "trap":
            line([(27, 62), (61, 62)], 3, metal)
            plate((27, 62))
        if kit == "plate":
            gear((hand[0], hand[1] + 6))
        if has("static hold"):
            gear((31, 60))
        if has("pushdown"):
            if has("straight-bar"):
                line([(44, 61), (65, 61)], 3)
            if reverse:
                hand = (55, 54)
            if one:
                hand = (45, 59)
        if p == "upright" and kit == "db":
            gear((37, 34))
        athlete(
            h,
            s,
            hip,
            k,
            f,
            e,
            hand,
            leg2=other,
            arm2=far,
            lift=p
            not in (
                "glute",
                "abductor",
                "extension",
                "legcurl",
                "nordic",
                "yoke",
                "windmill",
            ),
        )
        if not one and far and kit == "db":
            gear(far[1])
    push("</g></svg>")
    return "".join(shapes)
