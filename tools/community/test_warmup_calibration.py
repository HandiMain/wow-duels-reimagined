"""Offline evidence selection and replay checks. No transport or addon fixtures."""
from dataclasses import replace
from random import Random
import unittest

from warmup_calibration import (CUTOFF, DAY, NEUTRAL, Duel, experiment, freshness,
                                replay, seed_rating, select, trial)
from ranked_calibration import step


PRACTICE = Duel(CUTOFF - 60, 1, 1, NEUTRAL, 1)
FIRST = Duel(CUTOFF, 100, 2, NEUTRAL, 0, ranked=True)


class WarmupTests(unittest.TestCase):
    def test_completed_days(self):
        for days, expected in [(0, 1), (30, 1), (31, .75), (60, .75), (61, .5),
                               (90, .5), (91, .25), (120, .25), (121, 0)]:
            self.assertEqual(freshness(days * DAY + DAY - 1), expected)

    def test_neutral_without_proof(self):
        for d in (replace(PRACTICE, confirmed=False), replace(PRACTICE, knockout=False),
                  replace(PRACTICE, time=CUTOFF - 121 * DAY)):
            self.assertEqual(seed_rating(select([d, FIRST]), CUTOFF), NEUTRAL)
        self.assertEqual(select([PRACTICE]), [])

    def test_first_confirmed_even_loss_or_zero_credit(self):
        early = replace(FIRST, time=CUTOFF - DAY, identity=22, confirmed=False)
        later = replace(PRACTICE, time=CUTOFF + 1, identity=23)
        for win in (0, 1):
            records = [early, PRACTICE, replace(FIRST, win=win), later]
            self.assertEqual(select(records), [(PRACTICE, 1)])
            self.assertEqual(replay(NEUTRAL, [(records[2], 0)]), [1000, 1000])

    def test_same_second_and_late_replay(self):
        earlier = replace(PRACTICE, time=CUTOFF, identity=99, rival=3)
        later = replace(earlier, identity=101)
        initial = [later, FIRST, PRACTICE]
        corrected = select(initial + [earlier, PRACTICE])
        self.assertEqual(corrected, [(PRACTICE, 1), (earlier, 1)])
        self.assertEqual(corrected, select([earlier, *reversed(initial)]))
        self.assertNotEqual(seed_rating(corrected, CUTOFF), seed_rating(select(initial), CUTOFF))

    def test_conflict_stays_excluded(self):
        copy = replace(PRACTICE, win=0)
        self.assertEqual(select([FIRST, PRACTICE, copy, PRACTICE]), [])

    def test_skip_repeats_before_total_limit(self):
        others = [replace(PRACTICE, rival=i, identity=i) for i in range(2, 24)]
        repeats = [replace(PRACTICE, identity=i) for i in range(24, 50)]
        selected = select(repeats + [FIRST] + others)
        self.assertEqual([d.identity for d, _ in selected], [*range(6, 24), 48, 49])

    def test_expired_peer_cannot_raise_diversity(self):
        second = replace(PRACTICE, identity=2, rival=2)
        old = replace(PRACTICE, identity=3, rival=3, time=CUTOFF - 121 * DAY)
        self.assertEqual(select([PRACTICE, second, old, FIRST]), select([PRACTICE, second, FIRST]))

    def test_age_and_diversity_weights(self):
        for count, weight in [(1, .0625), (2, .125), (3, .25)]:
            records = [replace(PRACTICE, identity=i, rival=i, time=CUTOFF - 61 * DAY)
                       for i in range(count)]
            expected = NEUTRAL
            for _ in records:
                expected = step(expected, NEUTRAL, 1, weight * .5, CUTOFF)
            self.assertEqual(seed_rating(select(records + [FIRST]), CUTOFF), expected)

    def test_upset_and_uncertainty(self):
        def result(r, rd, win):
            d = replace(PRACTICE, peer=(r, rd, None), win=win)
            return seed_rating([(d, 1)], CUTOFF)[0]
        for win in (0, 1):
            self.assertGreater(result(1300, 60, win), result(700, 60, win))
        self.assertGreater(result(1300, 60, 1), result(1300, 250, 1))

    def test_budget_and_repeated_ranked_opponent(self):
        _, selected, ranked = trial(Random(1), 'rematches')
        self.assertEqual(len(selected), 20)
        self.assertEqual(sum(w for _, w in ranked), 4.5)
        limited = seed_rating(selected, CUTOFF, cap=1)
        self.assertGreater(limited[0], seed_rating(selected, CUTOFF)[0])
        self.assertEqual(replay(limited, ranked)[-1], replay(limited, ranked)[-3])

    def test_old_full_batch_still_fades(self):
        _, selected, _ = trial(Random(3), 'patch100')
        self.assertEqual(len(selected), 20)
        expected = NEUTRAL
        for duel, age in selected:
            self.assertEqual(age, .25)
            expected = step(expected, duel.peer, duel.win, .25 / 20, CUTOFF)
        self.assertEqual(seed_rating(selected, CUTOFF, cap=1), expected)

    def test_paired_expired_paths_and_repeatability(self):
        for row in experiment('expired', 5, 1):
            self.assertEqual(row[3], row[4])
            self.assertEqual(row[5:], (0, 0, 0))
        self.assertEqual(list(experiment('mixed', 4, 2)), list(experiment('mixed', 4, 2)))
