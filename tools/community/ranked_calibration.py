"""Offline RP01 calibration only. No imports from or writes to saved player data.

All populations, opponents and outcomes are synthetic. Glicko-1 equations are
from Mark Glickman (https://www.glicko.net/glicko/glicko.pdf); weighting and
per-duel periods are experimental extensions. Run with Python 3, stdlib only.
"""
import math
import random
from collections import defaultdict, deque

Q = math.log(10) / 400
DAY = 86400
WEEK = 7 * DAY
START = 1000
RD_FLOOR, RD_CAP = 50, 350
DRIFT = 35  # RD units per sqrt(week)
ELO = (5000, 5715, 6401, 7034, 7597, 8083, 8490, 8823, 9091, 9302,
       9468, 9595, 9693, 9768, 9825, 9868, 9901)


def half_up(x, scale=1000):
    return math.floor(x * scale + .5) / scale


def g(rd):
    return 1 / math.sqrt(1 + 3 * (Q * rd / math.pi) ** 2)


def probability(gap, uncertainty=0):
    return 1 / (1 + math.exp(-Q * g(uncertainty) * gap))


def period(rating, rd, opponents):
    """Unrounded Glicko-1 period; each (r, RD, outcome, weight)."""
    information = score = 0.
    for rival, rival_rd, outcome, weight in opponents:
        gg = g(rival_rd)
        e = probability(rating - rival, rival_rd)
        information += weight * Q**2 * gg**2 * e * (1 - e)
        score += weight * Q * gg * (outcome - e)
    variance = 1 / (1 / rd**2 + information)
    return rating + variance * score, math.sqrt(variance)


def inflate(rd, elapsed, drift=DRIFT):
    return min(RD_CAP, math.sqrt(rd**2 + drift**2 * max(0, elapsed) / WEEK))


def step(own, rival, outcome, weight, timestamp):
    """Candidate immediate per-match rating, RD, last positive-evidence time."""
    if not weight:
        return own
    r, rd, last = own
    rr, rrd, peer_last = rival
    rd = inflate(rd, timestamp - last if last is not None else 0)
    rrd = inflate(rrd, timestamp - peer_last if peer_last is not None else 0)
    nr, nd = period(r, rd, [(rr, rrd, outcome, weight)])
    return (half_up(max(-2000, min(4000, nr))),
            half_up(max(RD_FLOOR, min(RD_CAP, nd))), timestamp)



def project(rating, rd, credit, rivals, reliable_rivals, post_placement_credit=0):
    """Candidate public policy. Credits are full-equivalent (not quarters).
    None means hidden, including numerical history during placement.
    No clock-driven visible rank movement: use RD at last rated update.
    Post-placement credit excludes the qualifying reveal match.
    """
    if credit < 5 or rivals < 3:
        return None
    gap = rating - START
    raw = max(1, math.floor((START + 4*gap if gap >= 0
                            else 1000000/(START-4*gap)) + .5))
    master = (reliable_rivals >= 3 and rd <= 190) or (credit >= 12 and rd <= 155)
    grandmaster = master and credit >= 15 and post_placement_credit >= 10 and rd <= 120
    return min(raw, 999999 if grandmaster else 2999 if master else 2599)


def level(xp):
    if type(xp) is not int or not 0 <= xp <= 8192*125:
        raise ValueError("invalid bounded history XP")
    if xp < 500:
        return 1, xp, 500, False
    if xp < 2000:
        return 2, xp-500, 1500, False
    steps, progress = divmod(xp-2000, 1500)
    return 3+steps, progress, 1500, True


def glicko2_example():
    """Author Glicko-2 worked example, shift rating origin by -500."""
    scale, tau, sigma = 173.7178, .5, .06
    mu, phi = 0., 200/scale
    opponents = ((-100/scale, 30/scale, 1),
                 (50/scale, 100/scale, 0), (200/scale, 300/scale, 0))
    info = score = 0.
    for mr, pr, outcome in opponents:
        gg = 1/math.sqrt(1+3*pr**2/math.pi**2)
        e = 1/(1+math.exp(-gg*(mu-mr)))
        info += gg**2*e*(1-e)
        score += gg*(outcome-e)
    v, delta = 1/info, score/info
    aa = math.log(sigma**2)
    def f(x):
        ex = math.exp(x)
        return ex*(delta**2-phi**2-v-ex)/(2*(phi**2+v+ex)**2)-(x-aa)/tau**2
    lo = aa
    if delta**2 > phi**2+v:
        hi = math.log(delta**2-phi**2-v)
    else:
        k = 1
        while f(aa-k*tau) < 0:
            k += 1
        hi = aa-k*tau
    # Bisection with opposite signs suffices for this fixed example.
    for _ in range(60):
        mid = (lo+hi)/2
        if f(mid)*f(lo) > 0:
            lo = mid
        else:
            hi = mid
    sig = math.exp((lo+hi)/4)
    phistar = math.hypot(phi, sig)
    newphi = 1/math.sqrt(1/phistar**2+1/v)
    return START+scale*newphi**2*score, scale*newphi, sig


def elo_probability(a, b):
    gap = a - b
    i, rem = divmod(min(abs(gap), 800), 50)
    p = ELO[i]
    if rem:
        p += ( (ELO[i+1] - p) * rem + 25 ) // 50
    return (10000 - p if gap < 0 else p) / 10000


def elo_step(a, b, outcome, weight, adaptive=False):
    r, credit = a
    k = (max(24, 160 - 20 * credit) if adaptive
         else 40 if credit < 5 else 24)
    delta = k * (outcome - elo_probability(r, b[0])) * weight
    return r + (1 if delta >= 0 else -1) * math.floor(abs(delta) + .5), credit + weight


def pair_weight(queue, now):
    while queue and queue[0][0] <= now - WEEK:
        queue.popleft()
    daily = sum(t > now - DAY for t, w in queue if w)
    quarters = min((4, 4, 4, 2, 2, 1, 1, 0)[min(daily, 7)],
                   48 - sum(w for _, w in queue))
    if quarters > 0:
        queue.append((now, quarters))
    return quarters / 4


def population(seed, mode):
    rng = random.Random(seed)
    n = 48
    truth = [rng.gauss(1000, 250) for _ in range(n)]
    practice_shift = [rng.gauss(0, 200) for _ in range(n)]
    priors = [(START, None) for _ in truth]
    if mode == "mixed":
        priors = [(round(s + rng.gauss(0, 60)), 60)
                  if i < n // 2 else (START, None) for i, s in enumerate(truth)]
    warmups = []
    for t in range(480):
        a, b = rng.sample(range(n), 2)
        if mode == "clusters":
            b = (a // 3) * 3 + (a + rng.choice((1, 2))) % 3
        if rng.random() < .6:
            warmups.append((t, a, b, int(rng.random() < probability(
                truth[a] + practice_shift[a] - truth[b] - practice_shift[b]))))
    events, weights = [], defaultdict(deque)
    for i in range(1440):
        t = 21*DAY + i*1800 + (42*DAY if i >= 720 and mode == "return" else 0)
        if i == 720 and mode == "drift":
            truth = [x + rng.gauss(0, 200) for x in truth]
        a, b = rng.sample(range(n), 2)
        if mode == "clusters" and rng.random() < .95:
            b = (a // 3) * 3 + (a + rng.choice((1, 2))) % 3
        if mode == "selective":
            b = min(rng.sample([j for j in range(n) if j != a], 5), key=lambda j: truth[j])
        w = pair_weight(weights[tuple(sorted((a, b)))], t)
        outcome = int(rng.random() < probability(truth[a]-truth[b]))
        events.append((t, a, b, outcome, w, tuple(truth)))
    return priors, warmups, events


def replay(priors, warmups, events, model, prior_rd=250, practice_weight=0):
    rating = [(r, 0) if model.startswith("elo") else (r, rd or prior_rd, None) for r, rd in priors]
    if practice_weight:
        # Candidate seed: both fresh sides update from the same pre-practice
        # estimates; established sides are anchors, never modified by practice.
        # Hard optional 3-rival diversity, max two/rival and 20 per player.
        counts, accepted, rivals = defaultdict(int), defaultdict(int), defaultdict(set)
        staged = []
        for t, a, b, outcome in warmups:
            pair = tuple(sorted((a, b)))
            if counts[pair] >= 2 or accepted[a] >= 20 or accepted[b] >= 20:
                continue
            counts[pair] += 1
            for x, y in ((a, b), (b, a)):
                accepted[x] += 1
                rivals[x].add(y)
            staged.append((t, a, b, outcome))
        for t, a, b, outcome in staged:
            old_a, old_b = rating[a], rating[b]
            if priors[a][1] is None and len(rivals[a]) >= 3:
                rating[a] = step(old_a, old_b, outcome, practice_weight, t)
            if priors[b][1] is None and len(rivals[b]) >= 3:
                rating[b] = step(old_b, old_a, 1-outcome, practice_weight, t)
    logloss = 0.
    early_mae = []
    for i, (t, a, b, outcome, weight, true) in enumerate(events):
        old_a, old_b = rating[a], rating[b]
        if model.startswith("elo"):
            p = elo_probability(old_a[0], old_b[0])
            rating[a] = elo_step(old_a, old_b, outcome, weight, model == "elo-adaptive")
            rating[b] = elo_step(old_b, old_a, 1-outcome, weight, model == "elo-adaptive")
        else:
            ar = inflate(old_a[1], t-old_a[2] if old_a[2] is not None else 0)
            br = inflate(old_b[1], t-old_b[2] if old_b[2] is not None else 0)
            p = probability(old_a[0]-old_b[0], math.hypot(ar, br))
            rating[a] = step(old_a, old_b, outcome, weight, t)
            rating[b] = step(old_b, old_a, 1-outcome, weight, t)
        logloss -= math.log(max(1e-12, p if outcome else 1-p))
        if i == 119:
            early_mae = [abs(r[0]-s) for r, s in zip(rating, true)]
    errors = [r[0]-s for r, s in zip(rating, events[-1][-1])]
    rms = math.sqrt(sum(x*x for x in errors)/len(errors))
    cover = (sum(abs(e) <= 1.96*r[1] for e,r in zip(errors,rating))/len(errors)
             if model == "g1" else 0)
    return sum(early_mae)/len(early_mae), sum(map(abs, errors))/len(errors), rms, logloss/len(events), cover


def main():
    variants = [("elo-fixed",250,0), ("elo-adaptive",250,0)] + [
        ("g1",rd,w) for rd in (200,250,350) for w in (0,.25,.5)]
    print("Synthetic 48-player dynamic populations, 12 seeds x 1440 ranked duels per condition")
    print("mode/model/RD/warmup: early MAE, end MAE, end RMSE, log loss, nominal 95% RD coverage")
    for mode in ("cold","mixed","clusters","selective","drift","return"):
        totals = defaultdict(lambda: [0]*5)
        for seed in range(12):
            priors, warmups, events = population(1937+seed,mode)
            for variant in variants:
                values = replay(priors,warmups,events,*variant)
                totals[variant] = [x+y for x,y in zip(totals[variant],values)]
        for variant in variants:
            print(mode, *variant, *(f"{v/12:.4f}" for v in totals[variant]))


if __name__ == "__main__":
    main()
