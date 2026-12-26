module Holder where

import {-# SOURCE #-} Held (T)

same :: T a -> T a
same t = if null [t] then t else t
