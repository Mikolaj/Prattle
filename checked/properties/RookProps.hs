-- | What `rookmoves` is for: I name a side, a square and a position, and I get
-- every move that a rook of that side has from that square, each of them
-- once.
-- The rook goes along its column or its row over empty squares. It stops before
-- a man of its side and at the edge of the board, and it may take the first man
-- of the other side, the king like any other.
-- I name the side and the square, so it does not matter who stands on that
-- square: a rook, another man or nobody, the moves are the same.
-- Whether a king is in check does not matter here, nor how many kings there
-- are.
-- free up to 300: rookmoves: the order of the list; the answer for a start off the board; the answer for a board with a man off the board or with two men on one square
module RookProps where

import Board
import Move
import Say

-- Any two numbers, brought onto the board.
fieldOf :: (Int, Int) -> Square
fieldOf (a, b) = (1 + a `mod` 8, 1 + b `mod` 8)

-- A position with these men. A man whose square is already taken is left out.
setMen :: [(Piece, (Int, Int))] -> Board
setMen [] = emptyBoard
setMen (m : ms) = addMan m (setMen ms)

addMan :: (Piece, (Int, Int)) -> Board -> Board
addMan (p, q) b =
  if isVacant b (fieldOf q) then putPieceAt (fieldOf q) p b else b

isVacant :: Board -> Square -> Bool
isVacant b q = pieceAt b q == Nothing

movesOf :: Colour -> (Int, Int) -> [(Piece, (Int, Int))] -> [Move]
movesOf side start men = rookmoves side (fieldOf start) (setMen men)

goalOf :: Move -> Square
goalOf (Move t _ _) = t

-- Another square of the board, in the same column or in the same row.
onItsLines :: Square -> Square -> Bool
onItsLines s t = onboard t && t /= s && (fst t == fst s || snd t == snd s)

-- The numbers of columns or rows that lie between these two.
numbersInside :: Int -> Int -> [Int]
numbersInside a b =
  filter (\k -> min a b < k && k < max a b) [1, 2, 3, 4, 5, 6, 7, 8]

-- The squares between two squares of one column or of one row, without the two.
squaresInside :: Square -> Square -> [Square]
squaresInside (c, r) (c', r') =
  if c == c'
    then map (\k -> (c, k)) (numbersInside r r')
    else map (\k -> (k, r)) (numbersInside c c')

wayIsClear :: Board -> Square -> Square -> Bool
wayIsClear b s t = all (isVacant b) (squaresInside s t)

-- Nobody, or a man of the other side.
notOfSide :: Colour -> Maybe Piece -> Bool
notOfSide _ Nothing = True
notOfSide side (Just p) = colourOf p == opponent side

tellsWhomItTakes :: Colour -> Board -> Move -> Bool
tellsWhomItTakes side b (Move t taken turned) =
  taken == pieceAt b t && notOfSide side taken && turned == Nothing

-- A square in the column of this one, or else in its row.
lineSquare :: Bool -> Int -> Square -> Square
lineSquare inColumn k (c, r) =
  if inColumn then (c, 1 + k `mod` 8) else (1 + k `mod` 8, r)

mayGo :: Colour -> Board -> Square -> Square -> Bool
mayGo side b s t = t /= s && wayIsClear b s t && notOfSide side (pieceAt b t)

noneTwice :: [Square] -> Bool
noneTwice [] = True
noneTwice (t : ts) = not (t `elem` ts) && noneTwice ts

-- Each move ends on another square of the board, in the column or in the row
-- of the start.
-- not proved: the plain function is not connected to the program yet
p_staysOnItsLines :: Colour -> (Int, Int) -> [(Piece, (Int, Int))] -> Say
p_staysOnItsLines side start men =
  each (movesOf side start men) (\m -> is (onItsLines (fieldOf start) (goalOf m)))

-- The rook jumps over nobody: all squares between the start and the end of
-- a move are empty.
-- not proved: the plain function is not connected to the program yet
p_jumpsOverNobody :: Colour -> (Int, Int) -> [(Piece, (Int, Int))] -> Say
p_jumpsOverNobody side start men =
  each (movesOf side start men) (\m -> is (wayIsClear (setMen men) (fieldOf start) (goalOf m)))

-- Each move tells whom the rook takes: the man on the square where it ends,
-- always one of the other side, or nobody if that square is empty. A rook stays
-- a rook, so the move never says that it turns into something.
-- not proved: the plain function is not connected to the program yet
p_takesOnlyTheOtherSide :: Colour -> (Int, Int) -> [(Piece, (Int, Int))] -> Say
p_takesOnlyTheOtherSide side start men =
  each (movesOf side start men) (\m -> is (tellsWhomItTakes side (setMen men) m))

-- No move is missing: if nobody stands between the start and another square
-- of its column or row, and no man of its side stands on that square, then
-- the list has a move there.
-- not proved: the plain function is not connected to the program yet
p_goesWhereverItCan :: Colour -> (Int, Int) -> Bool -> Int -> [(Piece, (Int, Int))] -> Say
p_goesWhereverItCan side start inColumn k men =
  is (mayGo side (setMen men) (fieldOf start) (lineSquare inColumn k (fieldOf start)))
    ==> is (lineSquare inColumn k (fieldOf start) `elem` map goalOf (movesOf side start men))

-- No two moves of the list end on the same square, so none is there twice.
-- not proved: the plain function is not connected to the program yet
p_noMoveTwice :: Colour -> (Int, Int) -> [(Piece, (Int, Int))] -> Say
p_noMoveTwice side start men = is (noneTwice (map goalOf (movesOf side start men)))
