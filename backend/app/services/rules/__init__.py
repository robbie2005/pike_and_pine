"""Merchant rule engine — apply learned patterns before Claude.

Pipeline order:
  normalize merchant → apply rules → batch Claude for remainder
"""
