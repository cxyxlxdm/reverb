import concurrent.futures
import tempfile
import unittest
import server


class Claims(unittest.TestCase):
    def test_campaign(self):
        with tempfile.TemporaryDirectory() as folder:
            db = folder + '/test.db'
            codes = ['fake%d' % i for i in range(50)]
            server.seed(db, codes)
            def call(k, take=True, now=server.START):
                return server.allocate(db, str(k), take, now)
            self.assertEqual(call(0,True,server.START-1)['state'], 'early')
            self.assertEqual(call(0,False)['remaining'], 50)
            with concurrent.futures.ThreadPoolExecutor(12) as pool:
                same = list(pool.map(call, [0]*20))
                self.assertEqual({x['code'] for x in same}, {'fake0'})
                claims = list(pool.map(call, range(1,70)))
            self.assertEqual(sorted([x['code'] for x in claims if x['code']]),sorted(codes[1:]))
            self.assertEqual(call(70)['state'], 'empty')
            server.seed(db, codes)
            self.assertEqual(call(0,False)['code'],'fake0')
            self.assertEqual(call(0,True,server.END),{'state':'expired'})


if __name__ == '__main__':
    unittest.main()
