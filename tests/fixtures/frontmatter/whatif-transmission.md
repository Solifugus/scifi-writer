---
id:                   # <thread>-<seq>
thread:
seq:
sender:
source: firsthand     # firsthand | heard | retold
heard_from:           # character, when source is heard
events: []            # event ids this transmission is an account of
world_date:           # in the world's own words
world_tick:           # integer world clock, for ordering; any unit the world likes
earth_date:           # when Earth receives it; may be out of order
status: draft         # draft | scheduled | published
links: []             # transmission ids this one reacts to or causes
question:             # omit the whole block if there is no question
  form: text          # text | choice | poll
  options: []         # for choice and poll
  allow_comment: false # readers may add a sentence the author can quote
  window_days: 14
  stake:              # what the answer can change
---

Body, in the sender's voice, addressed to Earth.
