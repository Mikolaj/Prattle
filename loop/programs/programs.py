"""The programs of the loop, as rows. A NAME is as for start.sh."""

# with proofs: the handwritten parts are in programs/NAME/, one FUNCTION.hand
# for each function and whole modules of facts
PROVED = {
    # `weak`: the claims that can never say No, according to the printer.
    # `fits2` is about the existence of a number, which a test finds or gives up
    # on. So only AnTT checks this fact
    'Fill': dict(functions=['takeLine', 'fill'], facts=['FillFacts.fill-joined', 'FillFacts.fill-fits', 'EqFill.rest-shorter'], weak='fill_fits2',
                 second=[('takeLine2', 'EqTakeLine.takeLine'), ('lines2', 'EqFill.lines'), ('fill2', 'EqFill.fill')]),
    'Pay': dict(functions=['change', 'pay', 'paid'], facts=['EqPay.pay-less'],
                second=[('change2', 'EqChange.change'), ('pay2', 'EqPay.pay'), ('paid2', 'EqPaid.paid')]),
    # `Int`, and a type that contains itself: the first pass and the one with
    # GHC work; the second pass does not yet support a clause with a call inside
    # a constructor
    'Rope': dict(options=['--int'], functions=['weight', 'above'], facts=['RopeFacts.above-twice'], second=[('weight2', 'EqWeight.weight'), ('above2', 'EqAbove.above')]),
}

# without proofs: file, names, options for the printer
SMALL = ('less atMost equal minus order quotient remainder literal bare choose no two one orZero swapped largest distance divided modulo rest below next times byte'
         ' forced unused').split()
# for the cases that the other programs do not reach (reach.py)
FORMS = '''hue shade missing spelled letter plain vowel word alphabetic metres coerced point typed evaluated loaded negative wide huge signs compared tested both floored parted ordered product2 signed halves floors tests negated word8 word16 word32 word64 word0 int8 int16 int32 int64 sums8 sums16 sums32 sums64 sums0 ints8 ints16 ints32 ints64 parts8 parts16 parts32 parts64 parts0 cuts8 cuts16 cuts32 cuts64 overflowed carried doubled floored8 floored16 floored32 divided8 divided16 divided32'''.split()
STANDING = [
    ('programs/Small.hs', SMALL, []),
    ('../checked/programs/Fill.hs', ['takeLine', 'fill'], []),
    ('programs/Pay/Pay.hs', ['change', 'pay', 'paid'], []),
    ('../checked/programs/Board.hs', 'pieceAt emptyAtAll kingSquare colourOf kindOf onboard'.split(), []),
    ('../checked/programs/Move.hs', 'tryMove rawmoves bishopmoves rookmoves moveLine kingmoves knightmoves sift pawnmoves queenmoves kingincheck moveDetailsFor'.split(), []),
    ('../checked/programs/Zlib.hs', ('isHeader adler32 bigEndian littleEndian lsb msb next count number expect howMany nextCode word symbol used isComplete isLone isEmpty'
                                  ' matchLength matchDistance copyBack run fixedLengths fixedDistances').split(), ['--small=lsb,msb,nextCode,littleEndian,bigEndian']),
    ('programs/Count.hs', ['count'], []),
    ('programs/Kinds.hs', ['make', 'leaf', 'tight'], []),
    ('programs/Rope/Rope.hs', ['weight', 'above'], ['--int']),
    ('../checked/programs/Lift.hs', ['ride'], []),
    ('programs/Two.hs', ['twice', 'outer'], []),
    ('../checked/programs/Total.hs', ['total'], []),
    ('../checked/programs/Walk.hs', ['sevens'], []),
    ('programs/Edge.hs', ['down', 'next'], ['--small=down', f'--also=next:{2 ** 63 - 1}']),
    ('programs/Nats.hs', ['down', 'next', 'before'], ['--small=down']),
    ('programs/Whole.hs', 'down next digits mixed toNat toInt fromInt'.split(), ['--small=down']),
    ('programs/Forms.hs', FORMS, ['--integer', f'--also=wide:{2 ** 65 - 1},{2 ** 65}', f'--also=huge:{2 ** 65 - 1},{2 ** 65}']),
    ('programs/Strings.hs', ('vowel half wide plain after value quoted butLast shout line minutes cut equal only heads item counted numbered sized pairs three allOf each').split(), ['--integer']),
    # by authors who did not write the kit: six everyday programs, and Loan.hs,
    # about repaying a loan out of one pay; some functions of each, most of them
    # on text
    ('programs/everyday/Assay.hs', 'showCount'.split(), ['--integer']),
    ('programs/everyday/ClassReport.hs', 'decimalDigit grade readMark pupilLine'.split(), ['--integer']),
    ('../checked/programs/Cribbage.hs', 'readCard oneSuit pairPoints'.split(), ['--integer']),
    ('../checked/programs/Loan.hs', 'deduction thresholdForOnePay yearlyThreshold rate wholePounds'.split(), ['--integer']),
    ('../checked/programs/Receipt.hs', 'spaces total'.split(), ['--integer']),
    ('programs/everyday/ShelfCheck.hs', 'decimals key'.split(), ['--integer']),
    ('programs/everyday/SubnetPlan.hs', 'prefixLength readNumber readDigits'.split(), ['--integer']),
    ('programs/Literals.hs', 'atNatural bigNatural atWord atWord8 atChar atInteger bigInteger atInt8 atInt belowInt twoAt listAt countDown literal_eq plusLiteral'.split(), ['--integer', '--small=countDown', f'--also=bigNatural:{2 ** 64},{2 ** 64 - 1}', f'--also=bigInteger:{2 ** 64},{-2 ** 63 - 1},{-2 ** 63}',
     '--also=atWord8:255,511', '--also=atInt8:-128,128']),
]
