-- | A program from standard input to standard output as a function, so that
-- everything that accepts the prototype also accepts the Rattle program.
module Rattle (binary, viaBinary) where

import Control.Concurrent (forkIO)
import Control.Exception (IOException, try)
import Control.Monad (void)
import qualified Data.ByteString as B
import Data.Word (Word8)
import System.Environment (getEnv)
import System.Exit (ExitCode (..))
import System.IO (hClose)
import System.IO.Unsafe (unsafePerformIO)
import System.Process

-- | The output of the program and its exit status, for this input. It throws if
-- a signal ended the program.
viaBinary :: FilePath -> [Word8] -> ([Word8], Word8)
viaBinary path input = unsafePerformIO $ withCreateProcess (proc path []) { std_in = CreatePipe, std_out = CreatePipe } $ \i o _ p -> case (i, o) of
  (Just to, Just from) -> do
    -- in parallel, since a faulty program may write before it has read
    -- everything, and then neither side would continue; it is not an error here
    -- if the program stops reading
    _ <- forkIO (void (try (B.hPut to (B.pack input) >> hClose to) :: IO (Either IOException ())))
    out <- B.hGetContents from
    status <- waitForProcess p
    case status of
      ExitSuccess -> pure (B.unpack out, 0)
      ExitFailure n | n > 0 -> pure (B.unpack out, fromIntegral n)
                    | otherwise -> error ("ended by signal " ++ show (negate n))
  _ -> error "no pipes"
{-# NOINLINE viaBinary #-}

-- | The path of the Rattle program, from the environment.
binary :: FilePath
binary = unsafePerformIO (getEnv "RATTLE_BINARY")
{-# NOINLINE binary #-}
