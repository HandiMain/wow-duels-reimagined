"""Offline RP04 design experiment. Synthetic duels only, no addon or player files."""
import argparse
from collections import defaultdict, deque
from dataclasses import dataclass
from math import sqrt
from random import Random

from ranked_calibration import DAY, START, pair_weight, probability, step


NEUTRAL = (START, 250, None)
CUTOFF = 200 * DAY
CHECKS = (0, 1, 5, 10, 20, 40)


@dataclass(frozen=True)
class Duel:
    time: int
    identity: int
    rival: int
    peer: tuple  # Agreed pre-duel (rating, RD, last), or NEUTRAL if unknown
    win: int
    ranked: bool = False
    confirmed: bool = True
    knockout: bool = True

    @property
    def key(self):
        return self.time, self.identity


def freshness(seconds):
    days = seconds // DAY
    return max(0, 4 - max(0, days - 1) // 30) / 4


def select(records):
    """Input is resolved evidence. Discard conflicting copies, never count retries."""
    unique = {}
    for duel in records:
        if duel != unique.setdefault(duel.identity, duel):
            unique[duel.identity] = None
    valid = [d for d in unique.values() if d and d.confirmed]
    cutoff = min((d.key for d in valid if d.ranked), default=None)
    if cutoff is None:
        return []
    counts = defaultdict(int)
    selected = []
    for d in sorted(valid, key=lambda x: x.key, reverse=True):
        if d.ranked or not d.knockout or d.key >= cutoff or counts[d.rival] >= 2:
            continue
        age_weight = freshness(cutoff[0] - d.time)
        if not age_weight:
            continue
        selected.append((d, age_weight))
        counts[d.rival] += 1
        if len(selected) == 20:
            break
    return selected[::-1]


def seed_rating(selected, cutoff_time, one=.25, two=.5, cap=None):
    """One and two are fractions of normal practice weight. Optional cap for comparison."""
    rivals = len({d.rival for d, _ in selected})
    scale = .25 * {0: 0, 1: one, 2: two}.get(rivals, 1)
    if cap and selected:
        # Limit the fresh batch first so even a full old batch still fades.
        scale = min(scale, cap / len(selected))
    state = NEUTRAL
    for d, age in selected:
        # Snapshots already include pre-duel uncertainty. Age the evidence once.
        rating, rd, _ = d.peer
        state = step(state, (rating, rd, None), d.win, age * scale, cutoff_time)
    return state


def opponent(rng, known):
    truth = rng.gauss(START, 250)
    return truth, (truth + rng.gauss(0, 60), 60, None) if known else NEUTRAL


def trial(rng, case):
    skill = rng.gauss(START, 250)
    casual = skill + rng.gauss(0, 200)
    age = 0
    if case in ('patch100', 'expired'):
        casual = rng.gauss(START, 250)
        age = 100 if case == 'patch100' else 121
    count = {'friend': 1, 'trade': 1, 'feed': 1, 'two': 2, 'feed2': 2, 'sparse': 5}.get(case, 10)
    pool = []
    for _ in range(count):
        truth, peer = opponent(rng, case != 'cold' and rng.random() < .6)
        if case == 'veterans':
            truth = rng.gauss(START + 300, 80)
            peer = (truth + rng.gauss(0, 60), 60, None)
        pool.append((truth, peer, case != 'sparse' or rng.random() < .5))
    records = []
    for i in range(20):
        rival = i % count
        truth, peer, confirmed = pool[rival]
        win = int(rng.random() < probability(casual - truth))
        if case == 'trade':
            win = i % 2
        if case in ('feed', 'feed2', 'boost'):
            win = 1
        if case in ('throw', 'rematches'):
            win = 0
        if case == 'playful' and rng.random() < .5:
            win = 0
        records.append(Duel(CUTOFF - age * DAY - (20 - i) * 60, i, rival,
                            peer, win, confirmed=confirmed))
    # Fixed outcomes for every policy. A repeat-only run illustrates stalled recovery.
    ranked = []
    history = deque()
    for i in range(max(CHECKS)):
        if i == 0 or case != 'rematches':
            truth, peer = opponent(rng, rng.random() < .6)
        win = int(rng.random() < probability(skill - truth))
        duel = Duel(CUTOFF + i * 300, 20 + i, 100 if case == 'rematches' else 100 + i,
                    peer, win, ranked=True)
        weight = pair_weight(history, duel.time) if case == 'rematches' else 1
        ranked.append((duel, weight))
    return skill, select(records + [ranked[0][0]]), ranked


def replay(state, ranked):
    values = [state[0]]
    for i, (duel, weight) in enumerate(ranked, 1):
        state = step(state, duel.peer, duel.win, weight, duel.time)
        if i in CHECKS:
            values.append(state[0])
    return values


CASES = ('friend', 'trade', 'feed', 'two', 'feed2', 'sparse', 'cold', 'mixed', 'veterans',
         'patch100', 'expired', 'playful', 'throw', 'boost', 'rematches')


def experiment(case, runs, seed):
    rng = Random(f'{seed}:{case}')
    policies = {'proposed': {}, 'cap1': dict(cap=1)}
    if case in ('friend', 'trade', 'feed', 'two', 'feed2', 'sparse'):
        policies.update(less=dict(one=.125, two=.25), more=dict(one=.5, two=.75))
    else:
        policies.update(cap2=dict(cap=2))
    sums = defaultdict(float)
    for _ in range(runs):
        skill, selected, ranked = trial(rng, case)
        baseline = replay(NEUTRAL, ranked)
        for i, rating in enumerate(baseline):
            sums['base', i] += abs(rating - skill)
        for name, options in policies.items():
            path = replay(seed_rating(selected, CUTOFF, **options), ranked)
            for i, (r, b) in enumerate(zip(path, baseline)):
                delta = abs(r - skill) - abs(b - skill)
                sums[name, i] += delta
                sums[name, i, 'sq'] += delta**2
                sums[name, i, 'gap'] += abs(r - b)
    for name in policies:
        for i, n in enumerate(CHECKS):
            mean = sums[name, i] / runs
            se = sqrt(max(0, sums[name, i, 'sq'] / runs - mean**2) / (runs - 1))
            base = sums['base', i] / runs
            yield (case, name, n, base, base + mean, mean, 1.96 * se,
                   sums[name, i, 'gap'] / runs)


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--runs', type=int, default=6000)
    parser.add_argument('--seed', type=int, default=5276)
    args = parser.parse_args()
    if args.runs < 2:
        parser.error('need at least two trials per scenario')
    print('case,policy,ranked,neutral_mae,practice_mae,delta,paired_95_half_width,mean_abs_shift')
    for case in CASES:
        for row in experiment(case, args.runs, args.seed):
            print(*row[:3], *(f'{v:.3f}' for v in row[3:]), sep=',')
