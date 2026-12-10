#!/usr/bin/env python3
"""Host decoding/validation tests with synthetic transport replies (not hardware)."""
import contextlib
import importlib.util
import io
from pathlib import Path
import unittest
from unittest.mock import patch
ROOT=Path(__file__).resolve().parents[2]
spec=importlib.util.spec_from_file_location('cli',ROOT/'interactive/host/dsp_cli.py')
c=importlib.util.module_from_spec(spec);spec.loader.exec_module(c)
class HostTests(unittest.TestCase):
 def check_integer(self,op,width,mode,a,b,raws,flags=0,match=True):
  replies={'execute':(1<<58)|flags}
  if op=='mul': words=[(raws[0]>>(32*i))&c.MASK32 for i in range(8)]
  else: words=[(v>>(32*i))&c.MASK32 for v in raws for i in range(4)]
  replies.update({f'r{i}':v for i,v in enumerate(words)})
  with patch.object(c,'run',return_value=replies),contextlib.redirect_stdout(io.StringIO()):
   self.assertEqual(c.integer(op,width,mode,a,b),match)
 def test_signed_full_width(self):
  self.check_integer('mul',128,True,-(1<<127),-1,[1<<127])
  self.check_integer('div',128,True,-100,7,[-14,-2])
 def test_unsigned_full_width(self):
  a=(1<<128)-1
  self.check_integer('mul',128,False,a,a,[a*a])
  self.check_integer('div',128,False,a,1,[a,0])
 def test_special_cases(self):
  self.check_integer('div',8,True,-128,-1,[-128,0],1<<59)
  self.check_integer('div',8,True,-9,0,[-1,-9],1<<60)
  self.check_integer('div',8,False,9,0,[255,9],1<<60)
 def test_mismatch_detected(self):
  self.check_integer('mul',8,True,2,3,[7],match=False)
 def test_input_validation(self):
  for args in [('mul',8,True,128,1),('div',16,False,-1,2),('mul',9,True,1,2)]:
   with self.assertRaises(ValueError):c.integer_commands(*args)
  with self.assertRaises(ValueError):c.matrix_commands([[1]],[[1]])
  with self.assertRaises(ValueError):c.matrix_commands([[32768]*3]*3,[[0]*3]*3)
 def test_matrix_decoding(self):
  a=[[-32768]*7]*7;b=[[32767]*7]*7
  v=7*(-32768)*32767
  replies={'execute':1<<58}
  replies.update({f'c{i}':v&((1<<35)-1) for i in range(49)})
  with patch.object(c,'run',return_value=replies),contextlib.redirect_stdout(io.StringIO()):
   self.assertTrue(c.matrix(a,b))
if __name__=='__main__':unittest.main()
