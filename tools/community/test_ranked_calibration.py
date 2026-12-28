"""RP01 isolated mathematical acceptance examples; no live rating claims."""
import math
import unittest
from ranked_calibration import (DAY, WEEK, glicko2_example, inflate, level, period,
                                probability, project, step, pair_weight)
from collections import deque


class RankedCalibrationTests(unittest.TestCase):
    def test_authors_examples(self):
        r, rd = period(1000, 200, [(900, 30, 1, 1), (1050, 100, 0, 1), (1200, 300, 0, 1)])
        self.assertAlmostEqual(r, 964.10646, places=4)
        self.assertAlmostEqual(rd, 151.39890, places=4)
        r, rd, sigma = glicko2_example()
        self.assertAlmostEqual(r, 964.05, places=2)
        self.assertAlmostEqual(rd, 151.52, places=2)
        self.assertAlmostEqual(sigma, .06, places=4)

    def test_evidence_weight_and_symmetry(self):
        a = b = (1000, 250, None)
        win = step(a,b,1,1,1)
        loss = step(b,a,0,1,1)
        self.assertAlmostEqual(win[0]+loss[0], 2000)
        self.assertEqual(win[1], loss[1])
        warm = step(a,b,1,.25,1)
        self.assertTrue(a[0] < warm[0] < win[0])
        self.assertTrue(win[1] < warm[1] < a[1])
        self.assertEqual(step(a,b,1,0,WEEK),a)
        self.assertEqual(a,b)

    def test_uncertainty_and_inactivity(self):
        self.assertGreater(probability(400,60),probability(400,350))
        self.assertGreater(inflate(50,WEEK),50)
        self.assertEqual(inflate(350,WEEK),350)
        self.assertEqual(inflate(50,0),50)
        self.assertEqual(inflate(50,-1),50)
        a,b = (4000,50,0),(-2000,350,0)
        self.assertTrue(all(math.isfinite(x) for x in step(a,b,0,1,DAY)))
        self.assertLessEqual(step(b,a,1,1,DAY)[0],4000)

    def test_pair_budgets(self):
        q = deque()
        self.assertEqual([pair_weight(q, i) for i in range(8)],
                         [1,1,1,.5,.5,.25,.25,0])
        self.assertEqual(pair_weight(q,DAY),.25)
        self.assertEqual(pair_weight(q,WEEK+DAY),1)

    def test_public_projection(self):
        self.assertIsNone(project(1600,100,4,3,3))
        self.assertIsNone(project(1600,100,5,2,2))
        self.assertEqual(project(1000,250,5,3,0),1000)
        self.assertEqual(project(1800,150,5,3,0),2599)
        self.assertEqual(project(1500,180,5,3,3),2999)
        self.assertEqual(project(1450,180,5,3,3),2800)
        self.assertEqual(project(1800,155,12,3,0),2999)
        self.assertGreaterEqual(project(1800,120,15,3,0,10),3000)
        self.assertEqual(project(1800,121,15,3,0,10),2999)
        self.assertEqual(project(1800,100,14,3,3,10),2999)
        self.assertEqual(project(1800,100,15,3,3),2999)
        self.assertEqual(project(1800,100,25,3,3,9.75),2999)

    def test_five_frozen_rivals(self):
        for rival, rd, outcomes in [(1000,250,[1]*5),(850,60,[1]*5),
                (1400,60,[1]*5),(1400,60,[1,0,1,0,1]),(1000,60,[0]*5)]:
            p = (1000,250,None)
            for i,outcome in enumerate(outcomes):
                p=step(p,(rival,rd,None),outcome,1,i)
            display=project(p[0],p[1],5,5,5 if rd==60 else 0)
            self.assertIsNotNone(display)
            self.assertLess(display,3000)
            if rival==1400 and all(outcomes):
                self.assertGreaterEqual(display,2600)
            if not any(outcomes):
                self.assertLess(display,1000)

    def test_level_boundaries(self):
        for xp, expected in [(0,(1,0,500,False)),(499,(1,499,500,False)),
            (500,(2,0,1500,False)),(1999,(2,1499,1500,False)),(2000,(3,0,1500,True)),
            (2001,(3,1,1500,True)),(3499,(3,1499,1500,True)),(3500,(4,0,1500,True)),
            (2099,(3,99,1500,True))]:
            self.assertEqual(level(xp),expected)
        self.assertTrue(level(20*100)[3] and level(16*125)[3])
        self.assertFalse(level(19*100)[3] or level(15*125)[3])
        for xp in (-1, float("nan"), 1.5, 8192*125+1):
            with self.assertRaises(ValueError):
                level(xp)


if __name__ == "__main__":
    unittest.main()
