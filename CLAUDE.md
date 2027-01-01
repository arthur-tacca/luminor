# Plunder

A pass-and-play digital board game in Flutter/Dart for two to four players. It
is fully local: no networking, only pointer input and a little non-critical
local storage. It is developed as a web page, and there is an Android app of it
as well, which is the same game built for the phone itself. Expansions to the
base game are planned for later.

At first it was called Luminor. It still is at the head of its screens in every
theme but the one that is called Plunder too. That was asked for. The old name also
stays wherever no player goes by it and something would break: in the address of the
page, which was asked for as well, and so in that of the repository, in the package,
in the id and the file of the Android app, and in the names that things are kept
under.

The design has three parts, and each has a section of its own below:

- "The game" is the rules. It is settled.
- "The table" is how the table and the hands are laid out on the screen, and how
  the players use them. It is settled too.
- "The visual design" is how everything looks, within that layout and those ways of
  using it. The eight themes share the same layout, but for the tokens of two of them.
  A first visit gets Plunder. The other choices are Ultraviolet, Starlight, Homespun,
  Afterglow, Bramble, Bazaar and Prototype.

## Working agreement

- A change is worked through before it is committed. Try it out first, and show what
  comes of it: in pictures at the size of a phone if there is anything to see, and in a
  few versions if there is a choice. Go on with it until it is approved. Commit and push
  only then. An approval is for that change alone, and for all that goes with it: the
  tests, the notes here and the look at the live page.
- Work directly on `main`, and push there. That holds even for a session that
  starts out on a branch of its own. Use another branch only when that was agreed
  beforehand.
- Keep the history tidy: one commit for each change that was approved. What is on
  `main` is not rewritten, and corrections go in as new commits.
- Commit as `Arthur Tacca <20324099+arthur-tacca@users.noreply.github.com>`, as
  both author and committer. Check `git config user.name` and
  `git config user.email` in the clone before the first commit of a session and
  set them if they say anything else. End every commit message with the usual
  Claude co-author trailer.
- Keep personal details out of the repository: no names or email addresses of
  people in code, comments, documentation or commit messages, apart from the
  commit author above.

## The game

The rules. These are settled: ask before changing any of them.

- The rules are the ones in `lib/game/rules.dart`. Each is stated by a test in
  `test/game/rules_test.dart`.
- The cards and patrons are a set that was given, 90 cards and 10 patrons, kept
  in `assets/data/` with the set-up for each number of players. They are not to
  be tuned. The set treats all five resources alike: in each tier, whichever
  resource a card gives a bonus of, there are the same points and shapes of
  cost, and as much of each resource is asked for in all (a test checks this).
- On their turn a player does one thing: takes tokens (one each of three
  resources, or two of one from a pile of at least four), reserves a card, from
  the market or unseen from a deck, or buys one, from the market or out of
  those they have reserved. A player has at most three reserved cards, and gets
  a wild token with each, if there is one left.
- Paying for a card is automatic: coloured tokens first, wild tokens only for
  what is still missing.
- Nobody may end their turn with more than ten tokens: what is over is given
  back, and the player chooses which.
- A patron comes by itself at the end of the turn, one at most. If several
  would, the player chooses.
- A player who can do nothing at all skips their turn. When everyone in turn
  has had to, the game ends.
- A turn that is skipped ends like any other: a patron comes then as well, if one is
  due. That can only be one that the player chose another over before. The turn has
  been skipped all the same. That was asked for: at first no patron came at the end of
  such a turn, and one that was due was lost if the game ended there.
- Reserved cards are the one secret, whether they came from the market or
  unseen from a deck: only the player who has them may look at them, until the
  game is over.
- Reaching 15 points starts the final round, which goes on until everyone has
  had as many turns. When the last player in the turn order is the one who
  reaches it, the game ends at once.
- The most points win, and of players level in points the one with fewer cards
  bought. Players who are level in both share a place, and the next place is
  left out.
- Who goes first is drawn at random unless the players say.

## The table

How everything is laid out on the screen, and how the players use it. This is
settled as well: ask before changing any of it. Where a colour or a look is
named here, what matters is what it tells the player; how it is drawn belongs
to the visual design.

### The table and the pieces

- What nobody has claimed yet (the cards, the tokens, the patron tiles) is
  drawn realistically, as things lying on a table, and the staging area fairly
  so. The players' hands are the opposite: compact, and shown in symbols.
- The table is drawn in real perspective, as seen by an eye above it and a
  little in front (`Camera`). Far things are smaller, the edges of the table
  draw together into the distance, and whatever stands up from the table
  leans outward from the middle of the view. How far the eye is tilted and
  how much smaller the far edge is are two numbers in `camera.dart`.
- The hands, the staging area, all the buttons and the sheets are not on the
  table. They are flat on the screen. A piece that leaves the table is turned up
  to face the viewer on its way.
- The market is what the game is about, so it has as much of the screen as it can:
  about a third of that of a phone on its side, and a quarter of one that is held
  upright. That was asked for. On its side it was a fifth at first, and the hands and
  the tokens were what was seen first. Everything else makes room for it now.
- On the table, the market is four cards for each tier, with the draw piles to the
  left of it. The supply is to the right of it, two piles abreast, and the patrons are
  beyond that, under the buttons in the corner, in rows of two or three. Where they are
  larger for it, the first is by itself beside those buttons. On a screen that is held
  upright, and on any other where that leaves the cards larger, the supply is under the
  market and the patrons are in a row beyond it. The piles share out the width of the
  market there, most often three abreast, and on a phone all of them in one row.
- The row of the patrons begins over the first card. Only on an upright phone, where it is
  beside the buttons in the corner, it may begin at the very left of the table. The far
  draw pile is right before it then, but far enough off to hide nothing of it.
- A tile is to be four fifths as wide as a card, and is never wider. The cards come
  first: they are as large as if the tiles took hardly any room. What those leave is
  shared by the tiles and the tokens. Where it is not enough, both are smaller than they
  are to be by about the same share. That was asked for: beside the market the tiles were
  only half as wide as a card with three or four players. The tokens were to make room for
  them, but the cards were not.
- Beside the market on a phone on its side a tile is to be as wide as a card instead. That
  was asked for as well, and that only the tokens are any smaller for it. They give way
  before the tiles do there, but get no narrower for those than 20 points. With two players
  there is room for tiles like that on most phones, and with three or four they are as wide as
  they can be. That was chosen out of two: in the other the tiles and the tokens gave way
  evenly. With two players the stacks were tried three abreast as well. They need not be any
  smaller then, but the number of the middle one is between two of them. On tablets and
  computers four fifths of a card is large enough, and nothing was changed there.
- On an upright phone everything is one under another, and the cards would leave the tiles
  hardly any of the height. So they are nearly three quarters as wide as a card there from
  the start, and it is the tokens that make room for that, before the cards do. Both were
  asked for. Tiles that were small enough to go beside the buttons in the corner were
  tried, and were hard to read. The hands are larger there than they have to be only if
  there is height left over.
- Those buttons are as high there as on a screen on its side, if there is room for that.
  That was asked for: at first they were as low as the ones at the bottom on every upright
  phone. Beside the tiles there is room, and they go no lower than those. Where the tiles
  are under them they have only what is to spare, and can still be as low as that. A tap a
  little under a low one counts as well, but never one on a card. Beside a long row of
  tiles they are narrower.
- Things lie loosely on the table, with some space between them and around them all,
  and more between the market, the supply and the patrons. How much each gets is in
  one place in `BoardLayout`, as shares of a card's width. Where there is room to
  spare it goes between them, once the numbers by the draw piles have what they need.
- A patron tile is square on every screen and wherever it is shown, and what
  is on it is always in the same places, so that one picture will do for it.
- Where things are on a card and a patron tile is settled too. They keep to the
  edges, so that there is room for a picture. A card has a strip along the top,
  with its points at the left end and what it gives at the right. Its cost goes
  up its left side, from the bottom to the strip. A few cards cost four kinds
  of token: the fourth is beside the lowest, as all of them would have to be
  smaller to go one above another. On a patron tile the bonuses that it
  requires go up the left side in the same way, and its points are in the
  bottom right corner.
- A draw pile stands on its long edge, with its back towards the market, so that it takes
  hardly any room beside that. That was asked for: at first it lay flat. It is as thick as
  the cards in it. It stands in a slot in the table, which hides half of it, and its back is
  the one that the cards of that tier have anywhere else. The dots that count the tier are
  in the left half of that, one above another, as the other half is in the slot. They are in
  the same place on a card in a hand. All of that was asked for, and for every theme. For a
  while the dots were in a row in the middle, and no more than two of three could be seen.
  Before, there were other dots on the piles, that were stretched to make up for how much
  aslant they are seen, and those looked odd.
- A label by each draw pile says how many cards are in it, and has the shape of one. Both
  were asked for. It was round at first, and was chosen out of four then: one of the others
  lay on top of the pile, and two were plates at its end. It is to the left of the near end
  of the pile and off the cards, or nearly off them, which was asked for as well. It is as
  wide as the numbers in what a card costs, and in the same place however many cards there
  are. When there are none it is gone. A tap anywhere on it is one on the pile.
- Nothing is any smaller for those labels. The width that is to spare goes to them first,
  and moves the market to the right. Where there is too little of that, the nearest lies
  over a corner of its pile. On most phones on their side they lie over a corner of the
  next pile as well. They were tried further up, where they did not. Then it was asked for
  that their middle stays where it was when they were round.
- A pile of tokens is a stack of chips with a small label saying how many.
- Where a theme has vessels instead of chips, as Plunder and Bazaar do, they are
  not in piles but in clusters. That is the one thing that is laid out otherwise in
  one theme than in another. Those of a kind are in a neat stack, with one by itself in
  the middle on top. With two players that is the fourth, on three others. With three it
  is the fifth, on four others, and so it is with the wild ones whoever plays. With four
  players there are three on the table, three more straight on those, and the seventh on
  top. All of that was asked for. At first they stood side by side in some disorder. What
  is in each can be told, but not always at once how many there are. The ones on top are
  the first to be taken, and the others stay where they are. A tap on whatever is seen of
  a cluster takes one, and so does one on its label.
- That label is by the left side of the stack, in the colour of what is in it. It is at the
  least as large as the numbers in what a card costs, and larger where the tokens are. Both
  were asked for: at first it was small, and the same for all of them. It is low enough to
  hide nothing of what is in the vessels where it has the room, and keeps clear of the
  cards. When none are left it stays there and says 0, as nothing else shows what belongs
  there then. The label of a pile of chips lies on those, and has no need of a colour. It
  goes when they do.
- Where the supply is beside the market, the stacks at the right have theirs by the right
  side. That was asked for: when it was between two stacks, it looked as if it was the
  number of the other one. The last vessel that is left there is the one next to it.
- The three labels at either side are on a straight line then, which was asked for as well,
  even if that puts one a little more over its stack, or further from it. The line goes the
  same way as the sides of the cards. That was chosen out of two: in the other it was
  upright on the screen. The two labels side by side are level, and there is as much room
  between the cards and the first of them as between the second and the edge of the screen.
- Nothing is any smaller for those labels either. Where there is too little room for them
  beside the market, both lines lie over the outer vessels. What is in one vessel of a stack
  may be hidden by that, but never what is in the one on top. That was asked for, so that
  the tokens can be larger. At first the labels had room of their own, and the tokens were
  smaller for it, by nearly a fifth on large screens. Where the supply is under the market,
  as it is on a screen that is held upright, every label is by the left side.
- Those of a kind stand as close together as their shapes let them, which was asked for
  too. So the long ones are closer from front to back than side by side. But nothing ever
  goes into anything else.
- The middle that one of them stands in by itself is the one that the eye sees, which was
  asked for as well. Whatever is higher is seen further off than it is, and further out. So
  one that was right in the middle looked as if it stood on the two at the back. It is
  nearer now, by a little under two thirds of what its height does. With all of it, it
  would hide the one before it.
- Clusters need more of the table than piles, but are in the same places. The cards are
  hardly any smaller for it, and the hands are the same as ever. The tokens are to be
  about two fifths as wide as a card, however many play, or a little under a third where
  the patrons need the room. On a phone on its side those need more of it: with two players
  the tokens are about a third as wide as a card there, and with three or four that can be
  little more than a quarter. Where there is too little room, a stack is seen over some of
  the one behind it, and over the very edge of a patron. What leans outward goes on as
  far as the edge of the screen, but all of them stand on the table. All of that was
  asked for: while nothing hid anything, the tokens were a quarter smaller with three or
  four players than with two. Of the cards nothing is ever hidden, and what is on top of
  each stack is always seen. Where there is more room no stack hides anything.
- Where the wild tokens can be shut, as the chests in Plunder can, no more than one
  is ever open: the one that is staged with a card, or else the top one in the
  supply. When that has been reserved it shuts on its way to the hand, and then the
  next one opens.
- What is staged has a place of its own. It is never over anything on the table, not even
  over a draw pile. That was asked for, as it was too confusing. There are three places
  that it can be in, and it has the one that leaves the cards the largest (`Sharing`):
  - With three or four players on a screen on its side, in a strip between the hands
    and the table, as wide as a card. That goes on down to the edge of the screen.
  - With two of them, under their hands, as there is room to spare there. So the table
    begins right beside the hands.
  - Where the hands are along the bottom, as on an upright phone, in a band between those
    and the table, as high as a card.
- The buttons that make the move have a row to themselves along the bottom, under the
  table and the hands. That was asked for, on its side at first and then upright as well:
  before, they were among what is staged. The number of tokens is in that row too. Only with
  four players on a screen on its side it is not: the hands go on down beside the buttons
  then, as far as the edge of the screen, which was asked for as well.
- That row is low, as all that it has is taken from the cards, the tiles and the tokens. On
  an upright screen it is as low as it can be. On a screen on its side it was as low at
  first. Then it was asked for that it is nearly a quarter higher there: on a phone that
  makes the cards smaller by less than a thirtieth.
- On a phone on its side a little of the far draw pile is cut off by the top of the
  screen. That was preferred to smaller cards.
- The hands are down the left side on a wide screen. Two or three are close together at
  the top, and four are spread over all of the height. That was asked for. So on a phone
  they are as large with four as with two, and the cards are hardly any smaller for it. On
  an upright screen, where that leaves the cards more room, the hands are in a row along the
  bottom.

### The hands

- Every player's tokens, bonuses and points are on screen all the time, and the
  panels never move. The player to move is marked; nothing else about them
  changes. That hand is no larger than the others, which was asked for.
- The points are the largest number in a hand, at the right of it under the name,
  with no word beside them. The patrons a player has won are not
  shown in their hand, except in the points: they are seen among the scores.
- In the game, a player's avatar is in the top left corner of their hand, with
  their name beside it, and large: it is the first thing seen of whose hand it
  is. It is marked for the player to move, and so is their hand. A small tag at
  the top of it says "1st" for the player who went first.
- The hands are kept small and slim, so that the table has the room and is what is
  looked at. That was asked for.
- A hand is put together in the same way on every screen (`PanelLayout`). At the top
  are the avatar, the name and the points. Under those is a column for each resource,
  with the bonuses over the tokens. One more column has the reserved cards, in a small
  fan, over the wild tokens. All of it stands close together. A hand is as large as it
  takes to be read, and grows a good deal less than the screen does.
- The numbers of the bonuses and the tokens fill their symbols. Where a player has none
  there is only the empty symbol, with no number on it. Both were asked for. Before, the
  numbers were a third smaller and there was a zero wherever there was nothing, and they
  were hard to read.
- A reserved card in a hand has the dots of its tier down its left edge, where
  another card over it leaves them to be seen.

### Making a move

- A move is put together in the staging area. Tapping tokens in the supply,
  a card in the market or a deck, or picking one of the player's own reserved
  cards, moves it there, at the size it has on the table. In the strip beside the
  hands it begins level with the hand of the player to move, or ends level with it where
  there is too little room under that. In the band over the hands it is right over that of
  the player to move, as far as the edge of the screen lets it. That was asked for: before,
  it was always at the left there, by the hand of somebody else. Only where it is under the
  hands is it in the same place whoever is to move. Nothing marks the place, and but for
  the number of tokens nothing is written there. There are no popups for making a move. Once
  made, it can only be taken back from the menu.
- Nothing that is staged moves because something else is. Each token goes
  straight to a place of its own, of which there are three, and stays there.
- Tapping a pile or a cluster in the supply only ever takes a token from it. When
  the player can take no more of that kind, or no more at all, it does nothing.
  A staged token is put back by tapping it.
- How many tokens a player has, of the ten they may, is not in their hand: it matters
  only to that player, on their turn. It stands beside a small pile of tokens of no kind
  in particular. That was asked for: it is to be seen where the move is made, and nowhere
  else. It is at the left end of the row of the buttons, whoever is to move, and as high as
  they are, to look like a part of that row. Under hands that are at the left it is as wide
  as one of those. Over what is staged it looked like the number of the second of two
  players, and under four hands it would look like that of the last. So with four players on
  a screen on its side it is in the strip: level with the hand of the player to move, with
  what is staged under it, or over it for the last of them. All of that was asked for. It
  counts what is staged: the tokens, and the wild token that comes with a card about to be
  reserved. What a card costs is not taken off, as that is never shown. It looks different
  with something staged, and again when it is over ten. Once the game is over it is not
  there.
- The buttons that make the move are in the same places whoever is to move and
  whatever is staged. The first is the thing to do: "Take", "Buy", or "Reserve"
  for a card that cannot be bought. When what is staged can come to nothing, it is
  there but cannot be pressed. It is always as large, and in the middle of the whole
  screen from left to right, also where a camera is let into that. The cross, which puts
  everything back, is at the right end, and the second button is right beside it. The cross
  is as wide as that, which on a phone is twice as wide as it was at first. Only on an
  upright one there is no room for that. All of it was asked for. The buttons are low, so a
  tap right beside one counts as well.
- A card that can be bought and could be reserved as well has "Buy" as its
  first button and "Reserve" as the second. The second makes no move: it changes
  what is about to be done, and the two buttons change places. The move is made
  only by the first button, "Reserve" as it then is, and "Buy", which is the
  second then, changes it back.
- The staging area shows only what is being acquired, never what is paid for
  it. A card that is about to be reserved has the wild token that comes with
  it lying next to it, if there is one left. While it is about to be bought
  the token is not there, and no button shows it.
- A move that would leave the player with more than ten tokens is not made
  until they have chosen which to give back. They do that in a small panel
  over the middle of the dimmed table, which has a "Cancel" beside "Give
  back". Cancelling makes no move: everything is staged as it was, nothing is
  saved, and the last turn that can be taken back is still the one before.
- A player who can do nothing at all has the button "Skip turn" in the place
  of the first. It is not explained, and nothing is laid over the game for
  it, so that the menu can still be reached to take the last move back.
- Nothing marks which cards on the table a player can afford. A player's own
  reserved cards stick up out of the fan a little while it is their turn and
  they can afford them. Nothing records what a player did on their last turn.
- Reserved cards are all face down. They are small, and held at the right of the
  player's hand, in a small fan if there is more than one. The player whose
  turn it is taps their hand to look at them: a tap, not a long press, anywhere
  on it. All of them are then shown face up over the middle of the table, at
  the size of the cards on it, with the table dimmed and the hands not. Tapping
  one stages it, and the others go back. Tapping the table puts them all back,
  and so does tapping any of the hands, wherever it is: a second tap in the
  same place undoes the first. Nobody can get out another player's, until the
  game is over.
- The menu has "Undo last move". It takes the last turn back, whoever's
  it was, and only that one: the game is then as it was when that turn
  began, with the same player to move, and the pieces go back where they
  came from. A turn is the player's action together with the tokens they
  hand back and the patron they choose because of it. Once a turn has been
  taken back, nothing more can be until a move is made again: the button is
  still there, and cannot be pressed. What it takes back to is saved with
  the game, so a reload changes nothing about it.
- The words on the buttons of the menu are all as large, also on those that ask whether
  the game is to be abandoned. That was asked for: on an upright screen each was as large
  as its own button let it be, and the shortest were the largest. The menu is wide and low
  there now, as it is on a screen on its side. At first it was high and narrow, and its
  buttons were nearly as high as they were wide. That was chosen out of three: in one of
  the others only the words were changed, and in one the menu was as narrow as before.
- The cog can be used while a move is still being carried out, and that move
  taken back at once. If the rules then call for a sheet, the choice of a
  patron or the end of the game, that takes the place of the menu, or of the
  themes, and neither comes back when the players have answered it. At first
  it did, by itself: on the next player's turn, or back in a game that was
  over.

### Points and the end of the game

- A button beside the cog, with a cup on it, shows who has points for what.
  The table is dimmed, and the cards that score come out of every hand and
  lie next to it, slightly fanned out: one fan for each tier, and the
  patrons beyond them. Cards without points are not shown, and "No points"
  stands by the hand of a player with nothing that scores. A tap anywhere
  puts them all back. It is there at any time, whoever is to move, and
  changes nothing about the turn: what is staged stays staged. Only the buttons for
  that and the number of tokens are gone meanwhile, as the cards would lie over some of
  them.
- The cards that score lie in line across the players: a tier begins at the
  same distance from the hands for all of them. In a fan each card leaves the
  points of the one under it to be seen, and those with the most points come
  first. On an upright screen, where the hands are side by side, a tier goes
  on in a second fan behind the first rather than become too narrow to read.
  They are as large as the most that any player has allows.
- When a player reaches the target and others still have a turn, "Final
  round" is said over the middle of the table: large, for about two seconds,
  and then it fades. It is said once, there is nothing to press, and the next
  player can go on through it. From then on the hand of each player who has
  had their last turn says "Finished", over the foot of their avatar. The
  menu keeps its cog. When the last player in the turn order reaches the
  target the game ends at once, and none of this is seen.
- When the game ends, a notice over it says "Game over" and who won, and has
  two buttons: "Exit", which leads to the set-up screen, and "Back to game".
  Back in the game no move can be made, but everything can be looked at, the
  scores too, and each hand says "1st", "2nd" and so on over the foot of the
  avatar, where "Finished" was. Players who are level in both points and
  cards share a place, and the next place is left out. From there "Exit" is
  in the menu, in the place of "New game".
- Who won is one line under "Game over": "Ann wins". A first place that is shared is a
  draw. Between two players the line is only "Draw". Between all of three or four it is
  "Everyone draws", and between some of them it names those: "Ann and Bob draw". That was
  asked for: at first it was "Ann and Bob share the win" however many they were, and four
  long names in that line could hardly be read.
- Back in a game that is over there are no secrets. The reserved cards stay face down in
  the hands, but tapping any player's hand shows theirs over the middle of the table, as
  during the game. Tapping a deck shows the cards that were left in it. They come up out
  of it one after another, each turning over, into a row beside it over the market, and
  the rest stay there. Dragging to the right brings more of them: they move along, and
  pile up face up at the far end of the row. Dragging to the left sends them back the
  same way. A card is wherever the finger has it, and none is left half turned over. A
  tap anywhere puts all of them back.
- The cards of a deck that is looked through lie on the table like any
  others, exactly over the market and then one or more places beyond it. The
  last place is where they pile up. The deck itself and its number are not dimmed meanwhile.
  They come out as the market is dealt, the first to the far end. However many
  have to go back, it takes no longer.
- A game that is over is kept until "Exit" is pressed. After a reload the
  notice is there again. Its last move can still be taken back from the
  menu, and it then goes on.

### How the pieces move

- Pieces travel when they change place, and turn over in the air when they
  have to. A piece that goes into a hand shrinks into the symbol it joins,
  and the number there changes when it lands.
- A card always turns over sideways, never end over end. It does so the way it is going, as
  a wheel rolls: the edge furthest from where it is going comes up first (`Pose.over`). One
  that goes up or down the screen more than across turns as those do that come out of a draw
  pile or go into one: its left edge comes up first if it is to be face up, and its right
  one if it is to be face down. All of that was asked for. For a while such a card turned
  end over end, as every one did that went into a hand on an upright screen. Nobody had
  meant that, and the back of a real one would be upside down after it, with its dots at the
  right.
- In a draw pile a card is half way round already. It is drawn straight up out of that
  before it does anything else, and has only the rest of the way to roll.
- What is held up off the table is seen straight on, but a card that turns over there is
  given a perspective of its own: without it nothing shows which edge is the nearer, and it
  looks as if it turned the wrong way.
- Of two pieces in the air, the higher is drawn over the other.
- Whatever crosses a draw pile on its way goes over it, and its shadow goes up the side
  of the pile and across the top. That was asked for: when the pieces were as low as
  if there was nothing, the shadow looked painted on. No shadow of theirs falls on a
  hand or a button.
- A new game has its market dealt, the top row first. The cards come out of their
  decks, the first of a row to its far end and each after it not so far, so that
  none has to pass through another in the air.
- Tokens that are given back out of those just taken go from the staging area
  back to the supply, and never reach the hand.
- What a card costs goes straight from the hand to the supply when it is
  bought. The wild token that comes with reserving goes from the staging area
  to the hand, or straight from the supply if it was not staged.
- The mark of the player to move, the button to skip a turn, the news of the
  final round, the sign of a player who has finished and any sheet the rules
  call for wait until the last move has been carried out on the table.
- How long everything takes is at the top of `Motion`. It was twice as fast
  at first, which was too fast to follow. Only two things are as fast as that
  again: what goes to the staging area while a move is put together, or back
  from it, and a player's reserved cards when they come out to be looked at and
  go back. Both were asked for. What the move then carries out is not, and nor
  are the scores or a deck that is looked through.
- The further a token or a card goes, the longer it takes: about twice as long
  right across the screen as to the place next to it. That was asked for. At
  first the time was the same however far it was, and the tokens, which mostly
  cross the whole table, looked much quicker than the cards. They are still the
  quicker, but not by so much. Only what is dealt, what is just looked at and
  the patrons take a time of their own.

### Outside the game itself

- The game in progress is saved after every move, so that a reload or a
  closed tab loses nothing: the page opens in the game again, with nothing
  to press first. On a phone the invitation to full screen still comes
  before it. To start afresh, the game is abandoned from its menu.
- The game is open in one tab of a browser at a time, its set-up screen
  included. A second tab shows only that the game is open in another, with
  nothing to press. It carries on by itself when that one is closed: in the
  game as it was left, or on the set-up screen. Nothing of the sort is done
  where the game is not in a browser.
- The set-up screen has the title at the top, with the button that starts a
  game, "Start", on the same line. Under them, in the middle of the width, is one table
  with a row for each player: their avatar, their name, and a button with
  their place in the turn order. The columns have no headings, and nothing
  is written there about how it works. While a name is typed with an
  on-screen keyboard up, the screen moves by itself to keep that name in
  view. In the game, the menu is behind a cog.
- How many play is chosen in the same table. The buttons for two, three and
  four players stand well to the left of it, each by the row of the last of
  that many, and stay where they are whatever the number is. Each shows that
  many people, one behind another in a row. The table always has a row for
  every player there can be: the rows of those who are not playing are drawn
  faintly, and nothing in them can be used.
- Each player has an avatar, to the left of their name. Tapping it brings up a
  screen of its own with all the avatars in a grid. Any of them can be picked, also
  one that another player has, and nothing there marks those. That was asked for: at
  first no two players could have the same. Each has a different one until somebody
  picks. They are kept between visits with the names.
- What one of them picks changes nobody's avatar but their own, whether the others are
  playing or not. So any number of them may have the same, and whoever joins may have that
  of somebody who plays. That was asked for: for a while whoever was not playing was given
  another one when a player picked theirs, so that nobody who joined looked like another by
  chance.
- Whoever sits a game out is not forgotten. The name that they have typed and their avatar
  are in their row again when that game is left, faint as the row is, and on the next visit
  as well, for when they join again. That was asked for: before, both were gone as soon as
  a game was started without them. It was chosen out of two. In the other they were only
  remembered for as long as the page was open, and a page is opened anew more often than
  anybody asks for. A name stays there until somebody changes it, for which that player has
  to be among those who play.
- A name has eight letters at most, so that it can be read over the avatar.
- A player who types no name is called "Player 2" in the game, and has an
  empty box again the next time. Nobody types that as a name, so a name like
  it is never taken for one that was typed.
- On the set-up screen who goes first is left to chance at first. While it is,
  every place in the turn order shows a die. Tapping a place makes that player
  the first, and the others follow round the list: 1st, 2nd and so on. Tapping
  the first again leaves it to chance: there is no button of its own for that.
  The choice is for one game: coming back to the set-up screen leaves it to
  chance.
- A phone or tablet that is not full screen is invited to tap to go full
  screen and lock to landscape: when the page opens, and again whenever full
  screen is left, over whatever is on show then. Going full screen does not
  end that. Only "Continue" does: after it the invitation is not made again
  for as long as the page is open, whether or not full screen is entered and
  left afterwards. That is not kept between visits, so a page opened again
  asks again.
- That invitation is all a phone or tablet is ever asked. It has the name of
  the game, the button for full screen, which is the one filled in, and
  "Continue", a plain button of the same size under it. Nothing asks for the
  device to be turned and nothing says how the game is best played: held
  upright, it is laid out upright, and going full screen is what turns it on
  its side.
- In a browser on Android, the invitation offers the Android app as well: "Install
  app" is one more plain button of that size, under the others and as far from
  them as they are from each other. It has the browser download the newest
  release and does nothing else, so that the invitation is still there to go on
  from. That was asked for, so that whoever is given the address of the page
  finds the app there too. It is offered nowhere else.
- On a phone or tablet, every screen has a small button for full screen in
  its top right corner, for as long as the page is not full screen. It is
  beyond the button that starts a game on the set-up screen, beyond the one
  that leaves the avatars, and beside the cog in the game, in a corner that
  the scores have a button in as well. The invitation to full screen has
  none, nor has what a second tab shows. A computer has no such button: full
  screen is offered where the invitation to it is made, and nowhere else. The
  menu of the game does not offer it: the button beside the cog is the way to
  it.
- The Android app fills the screen from the start and is always on its side,
  either way up. So it has neither that invitation nor that button. Going back,
  in the way that Android has for it, leaves the app from anywhere in it. The
  game is kept, as ever.
- Where nothing but a refresh will help, the page asks for one: "Refresh to continue", with
  a button "Refresh" that does it. That was asked for, and that nothing else is said there:
  at first it was "Please refresh the page to carry on.", with a second line to say that
  the game is saved. It covers everything and is plain, in no theme, as the game may be
  unable to draw anything. That happens when a phone has taken the pictures away from the
  page while it was in the background: what is under them was seen instead then, the game
  under the invitation to full screen. It also happens when a browser shows the page as it
  kept it, and there has been a newer one since. A game goes on afterwards as it was, but
  for what was staged.
- No finger switches on what a screen reader is given. On a phone a tap on the very middle
  of the page did, among the first few of a visit. That tap was lost, and from then on one
  on the tokens could take from another stack than the one that was seen there. It was
  asked for that the page keeps that from happening, and no more. That was chosen out of
  three. In the others no screen reader could ask for it either, or a tap was right with
  it on as well. So a screen reader can still ask, which has not been tried with a real one,
  and all is as it was for one that has.
- A picture that does not come is asked for again. A network may lose one, and when the
  list of themes is brought up with no network, none of those of the other themes come.
  Each theme that is short of some asks again by itself: 2 seconds later, then after 4, 8
  and 16 more, and from there on every 30, but not while the page is behind another. It
  also asks at once when the game opens with it, when it is chosen, when the list of themes
  comes up and when the page is on show again. All of that was asked for. Before, whatever
  did not come the first time was missing until the page was opened again. It was chosen
  out of three: the third way was to go by the browser saying that the network is back,
  which does nothing for a single picture that was lost.
- How large words and figures are goes by the screen alone. That somebody has
  larger letters set on their phone changes nothing.
- Holding the cog down, instead of tapping it, brings up the themes there are.
  That is a back door, and nothing in the game says that it is there. Each
  theme is shown by a few pieces that are drawn in it, and has its name under
  them. A tap on one gives everything that look at once, and they stay up, so
  that one can be tried after another, until "Back to game" or a tap beside
  them. What is staged stays staged. The choice is kept for the next visit.
- A list at the top right of the same window says how the lights in the
  tokens go up and down, for the themes that have any. With the others it is
  faint and cannot be opened. It opens over the window, with all the ways there
  are, each with a small token of every kind that does just that. A tap on one
  of them chooses it and closes the list, and a tap anywhere else only closes
  the list. The choice goes for every theme with lights, and is kept as well.
- Next to the list, or under it on an upright screen, is "Cards too", with a box
  that is ticked while the lights on the cards go up and down as well as those in
  the tokens. At first they do not. A tap changes it at once, and that is kept too.
  It is faint for the themes that have no lights.
- Beside those, or under them where it would be too short there, is a slider with
  two knobs for how far down and how far up the lights go, from 0% to 100%, in
  steps of 5. The knobs are two light bulbs, each as bright as it says. Neither
  goes past the other. It works at once and is kept, and is not there for the
  themes that have no lights.
- While they are "Flickering" there is another slider under that one, for how
  quickly they do: from 0.5 to 5 Hz, in steps of 0.1. Its knob is a light bulb
  that flickers with them. It works at once and is kept as well. A theme that has
  no lights has neither of the two, but leaves the room for them, so that nothing
  moves when one theme is tried after another.

## The visual design

How everything looks, within the layout and the ways of using it above. It
comes in themes. A theme says what is printed on the pieces, how the table and
what is behind it look, what the avatars are, which letters are used, and how
the hands, the buttons and the other controls look, outside the game itself as
well. It does not say where any of that is, but for how high its tokens are: chips lie in
piles, and vessels stand in clusters.

### What every theme keeps to

- It is a real board game: cards, round tokens a bit like poker chips, and a
  slight depth to everything. In Plunder the tokens are small barrels instead, and
  in Bazaar small baskets, in the shapes of the resources. That was asked for.
- The resources are white, blue, green, red and black, in that order, and the wild token
  is gold, a slightly dark yellow, or a bright one in Plunder. Each resource has a shape
  as well: white a triangle standing on one of its sides, blue an ellipse, green a
  rectangle and red a square with the corners cut off, and black a rectangle (`shapeOf`).
  The gold one can have any shape that suits the theme. Code and data use the names of the
  colours.
- The game is Plunder in the tab of a browser, on the screen of a phone, among the
  releases of the app and wherever else it has only one name, whichever theme was
  chosen. Only what is at the head of its screens goes by the theme: Plunder in the one
  of that name, and Luminor in all the others.
- A theme can show a resource in another colour, as Ultraviolet does with the
  black one. It is then called by that colour wherever it is spoken of, but
  keeps its name in code and data. Whatever is said below of the colours of the
  resources goes for the ones they have in that theme.
- A theme can have another word for a patron as well, as Plunder does. They are patrons in
  code and data all the same, and in these notes.
- Each shape is a little tilted, always by the same angle wherever it is
  (`tiltOf`), as they look wrong square to what they are on.
- The light comes from the top right, and shadows fall to the bottom left. That was
  asked for: so no draw pile throws its shadow on the market. The scenes printed on the
  cards have a light of their own.
- The shadow of whatever stands on the table is sharp where that touches it, and the
  softer the higher the part is that throws it. It is a little darker still right round
  the foot. With shadows that were as soft all over, the tokens seemed to hover. It ends
  where the table does, unless there is something right under that for it to fall on.
- Shadows are not very dark: 22.5%, but for right round the foot. That was asked for: what
  makes them look real is how their sharpness varies, not how dark they are. With 52% at
  first and then with 30% they were too much. They were tried at 15% and at 7.5% as well.
- The symbols that count tokens and cards, in the hands, in what a card costs
  and in what a patron requires, have no shapes, only their colour and a
  number. The numbers fill them, so that they can be small and still be read.
- What marks the player to move and the button to press can never be taken for
  one of the resources.
- The backs of the cards have a colour for each tier, and dots that count it.
  They have nothing to do with the resources, and are not to be taken for them.
  The fronts are to stand out more than the backs.
- The number by a draw pile is on the same label as those of the tokens, but for its shape.
  Where these have the colours of the resources, as in Plunder and Bazaar, it has that of
  the backs of its cards.
- What a card costs and what it gives are what it is for. A picture on it is
  quiet, and leaves the left edge and the strip along the top to them.
- Whatever is of a resource can be told from what it is on. So the black one
  has a light line round it, as it is seen on dark things, its own cards among
  them. Where a theme is light, the white one has a darker line round it as
  well.
- A theme is dark or light throughout. Words are the same colour whatever they
  are on, but for those on buttons and labels, which may have others.
- The number of tokens of the player to move looks different with something staged, and
  again when it is over ten.

### Starlight

The first design that the game was given, and what Ultraviolet is made out of.
It is made of lights, space, the future and robots, after the name that the game
has in it, and is meant to be fun.

- The resources are lights of the future, each in its shape and colour: white
  a stone cut in steps, blue a dome, green rows of small lights, and red a
  reflector with ribs. The black one goes down in steps instead, into the
  dark. The wild token is something else altogether, an old light bulb.
- The black light shines black. That makes no sense, and is meant. Where
  another light would fall on what is round it, this one takes the light away,
  the more the nearer. It does so on its token and its cards, round its pile on
  the table and in its towns on the planet. On its cards whatever else shines
  is black as well: flames, sparks, eyes and windows. None of that can be seen
  unless there is some light to take. So the plate of its token is bright, its
  cards are not as dark as they could be, and the strip along the top of them
  is lighter than the rest, where that of the others is darker.
- A token is a chip with the light set into it. It has small lamps round its
  rim, which go on down its side like the stripes of a poker chip.
- The light of a token glows well beyond its own shape: over the rim, and on
  the table round it. There it is under all the pieces, so that none of them
  takes on the colour of another. The rim has no glow of its own. On the cards
  the lights glow much less, 30% of what they do on the tokens, and never
  past the edge of the card, unless they are to go up and down as well. The
  symbols in the hands do not glow at all.
- How strong a light is has two halves. At 50% it is as those on the cards are
  while they stay as they are: lit, with 30% of its glow. Below that it goes
  dark. Above it the glow grows and the light itself burns ever brighter: at
  100% it is white in its middle, and has its colour towards the edge and in
  its glow. All of that was asked for. When the light and its glow only went up
  and down together, there was no strength at which one looked like those on
  the cards.
- What burns white is what is brightest in a light already: the rows of small
  lights, the tubes, the filament. A light that is white all over has lost its
  shape and its colour. The white one cannot get any brighter, so it lights up
  what is right beside it, and the black one gets as dark as can be.
- The lights in the tokens can go up and down, and what they throw on the table
  goes with them. The rims stay as they are. Until something else is chosen they do
  not: they are steady at 80%, and those on the cards stay as they are. That was
  asked for when all the ways had been tried. If they are to, they go from 50% to
  80% at first. From 80% to 100% nobody noticed. There are eight ways to choose
  from (`Pulse`):
  - "Steady": not at all. They are as bright as they are ever to be, which is what
    the upper knob of the slider says.
  - "Rarely": one token glows for two seconds, and 10 to 20 seconds after it
    began comes the next. There are never two at once. That was asked for, and
    is to stay so. With the lights on the cards it is one token or one card.
  - "Now and then": each glows about every 15 seconds, at a time of its own.
  - "One by one": they follow one another in the order of the resources, the
    wild one last.
  - "In turns": every other one goes up while those between them go down.
  - "Together": all of them at once.
  - "Drifting": each at a pace of its own.
  - "Flickering": each goes up and down all the time in a quick wave, but only
    in the lowest quarter of how far they go. About every 15 seconds, at a time
    of its own, it goes all the way up and down again, which takes a second in
    all. That was asked for: at first it took two, and the wave had no order in it
    and was twice as high, which was too jagged. There are 1.7 waves a second
    until something else is set. Each light is up to 9% quicker or slower than
    that, and never the same for long: it goes up to 12% beyond its own pace and
    back. That was asked for. At first both were twice as much.
- The lights on the cards can go up and down as well. That is only the one in
  the strip along the top. The picture, with whatever shines in it, the ground
  of the card and what it costs always stay as they are. The light then glows on
  its strip and past the edge of the card, at the top and the side, but hardly
  below the strip, where the picture is.
- Each card does that at a time of its own. That was asked for: they are not to
  go with the others of their colour, nor with the tokens of it. The tokens do
  what they would without the cards. With "One by one" the market has a round of
  its own beside that of the tokens, along the rows and back again. With "In
  turns" no two cards are alike that are beside or above each other. Only with
  "Together" do all of them go at once.
- The fronts of the cards tell what becomes of the lights. In the first tier
  they are being made (set down by a claw, welded, poured, cut from a plate),
  in the second they are a part of something (a hand, an engine, a circuit
  board, an eye), and in the third of something whole (a robot, a rocket, a
  rover, a space station). There is a picture of each in the colour of every
  resource, with the light of that resource in it. A card has the one that its
  id gives it (`Starlight._pictureOf`).
- The backs are plain: a panel of six-sided cells, teal for the first tier,
  copper for the second and violet for the third. The dots are as many of the
  cells with a lamp in them.
- The avatars are twelve robots, each on a dark ground of its own that is none
  of the colours of the resources. The patrons are ten of the same robots, seen
  closer. Which one is on which tile is fixed (`VISITORS` in
  `tool/art/make.py`) and means nothing: a player gains nothing by getting the
  tile with their own.
- The table is a board of dark metal with a strip of light round it, high over
  a planet at night. There is a bay in it for each card and patron tile, and
  for each pile of tokens a ring in its own colour, which is seen where there
  are none.
- The planet is covered with towns, with roads from one to the next. Each has
  the lights of one resource, or of the wild token, and no neighbours have the
  same.
- Violet is the light of the board itself, and what marks the player to move,
  the button to press and whatever is chosen. What the players use is dark
  glass with a pale line round it.
- A symbol that counts something is a lamp. It is off when there is none.
- Points are pale yellow. In a hand they are behind black glass.
- Everything is written in one heavy weight of Exo 2. Its file has only Latin
  letters. Any others that are in a name come from Roboto, which Flutter
  brings with it.

### Ultraviolet

Starlight with one of the lights changed: instead of the black one there is a
deep purple one. In everything that is not said here it is Starlight, and
whatever is changed there changes here as well.

- The purple light has the shape of the black one. It is two glowing tubes in a
  shallow case, like the lamps that make other things shine in the dark. It
  shines as the others do, and its token, its cards and its towns are like
  theirs: nothing is left of the darkness round the black one.
- As purple is a resource here, nothing may be violet that could be taken for a
  sign of it. The light of the board, with all that it marks, is aqua, and so
  is the air of the planet. The words on the button to press are dark, as white
  ones could not be read on it. The backs of the third tier are like graphite,
  and the two robots that are on violet and on purple in Starlight are on greys
  and browns, among the avatars and the patrons alike.

### Homespun

A game that somebody has sewn. It is as far from Starlight as it could be: it
is day and not night, everything is soft, and nothing shines. It is the one
theme that is light.

- The resources are buttons, each in its shape and colour, sewn on with pale
  thread, and the white one with blue. White has three holes, blue and black
  have two, and green and red have four, with the thread crossed on the red
  one. The wild token is no button but a ball of golden wool.
- A token is a round of felt in the colour of the resource, with stitches over
  its rim that go on down its side. The button lies on cream cloth in the
  middle, but for the white one, which has a slate blue under it to be seen on.
- The fronts of the cards are felt in the colour of the resource. They tell
  what becomes of the buttons: in the first tier what they are sewn on with (a
  needle, a spool of thread, scissors, a pincushion), in the second clothes
  that have one on them (a mitten, a hat, a cardigan, a boot), and in the third
  whole toys (a teddy bear, a whale, a balloon, a horse on wheels). There is a
  picture of each in the colour of every resource, with a button of that
  resource somewhere in it. A card has the one that its id gives it.
- The strip along the top of a card is a label sewn over it, of the same cloth
  as there is in the middle of a token of its resource.
- The backs are knitted, each with a pattern in a paler wool: teal with waves
  for the first tier, cinnamon with diamonds for the second and plum with stars
  for the third. The dots are plain cream buttons.
- The avatars are twelve soft toys with buttons for eyes. Each is before a
  piece of printed cotton that is held in a hoop, as for embroidery. The
  patrons are ten of the same toys, in a frame of felt, with a round of it sewn
  over the corner for the points. Which one is on which tile is fixed
  (`VISITORS` in `tool/art/homespun.py`) and means nothing, as in Starlight.
- The table is a mat of linen with a binding round it. There is a pocket in it
  for each card and patron tile, and a small crocheted mat for each pile of
  tokens, with stitches in their colour.
- It lies before hills of patchwork, under a sky with clouds of cotton wool.
  Buttons grow in the fields, one kind in each. The sun is a ball of the golden
  wool, and one of the sheep has a fleece of it.
- Pink marks the player to move, the button to press and whatever is chosen: the hand
  has a cord of pink wool round it, and the hoop of its avatar is wound with the same.
  What the players use is of denim sewn with orange thread, and what words are on is
  cream cotton. So is what the number of tokens is on, as it could hardly be read on the
  denim.
- A symbol that counts something is a piece of felt. Where there is none, only
  the stitches are there that it would be sewn on with.
- Everything is written in dark brown, the points on the cards and the tiles
  too. In a hand they are light, on a patch of leather like the one on a pair
  of jeans.
- Everything is in one heavy weight of Grandstander, whose letters look as if
  they were cut out with scissors. As with those of Starlight, only the Latin
  ones are in the file.

### Afterglow and Bramble

Afterglow has glass LED tokens and a filament bulb for the wild token. Its
cards progress from making the lights to fitting them in parts and finally
to whole robots. Bramble has stamped wooden counters, a golden acorn and
woodcuts of plants, creatures and woodland homes.

Both use `IllustratedLook`. Each has twelve portraits on one sheet, four
across. The ten patron tiles use a fixed selection of those portraits,
independent of the players. Two sheets of card illustrations have three
rows each, one per tier, with three pictures in a row. The look colours
the print for the resource, and the same card always has the same picture.
The backdrop has a separate version for upright screens.

The dots on the backs of their cards have a frame of their own: in
Afterglow a chip on a circuit board, with a striped sun behind it, and in
Bramble an oval in the woodcut.

### Plunder

What a first visit gets. That was asked for: before, it was Ultraviolet. It is a game
among pirates, on the deck of a ship. The resources are what they fight over, and each
token is the thing itself and no picture of it on a chip.

- The resources are what pirates carry off, in open barrels of the shapes that the
  resources have: three halves of coconuts in the white one, all with the white side
  up, two bottles of rum in the blue one, limes in the green one, two of them cut, two
  rolls of silk in the red one and eight cannonballs in the black one. The wild token
  is an open chest of doubloons, which buy anything in any port. Round barrels were
  tried as well, and the shaped ones were chosen.
- A barrel is as high for its width as a real one is, but has straight sides. It has
  staves of plain wood, and a dark line goes round all of it, to tell it from those
  beside it. All of that was asked for: at first they were little more than a third as
  high, which looked squat, and ran together. The chests were made twice as high as well,
  and have a lid that can be shut.
- Round the top of a barrel goes a broad flat rim in the colour of the resource. That is
  what shows its shape on a phone, so nothing else on it has a colour: the hoops are of a
  dark brown. What is in there is as large as ever and lies over the rim here and there.
  All of that was asked for. Before, there were bright hoops in the colour at both ends,
  and what one saw from above were the ends of the staves. The rim was chosen out of four.
  In one of the others what is in there was a little smaller and kept clear of it, one had
  a pale line round it, and one was a thick rope. A white line in the place of the dark one
  was tried too, round the blue and the black ones.
- The rim of the blue ones has a thin edge of light blue along the outside, and that of the
  black ones a grey one, as if the light caught it there. That was asked for: those two are
  so dark that they ran together with the dark line. White edges were tried first, and stood
  out too much. Barrels without the dark line were tried as well. They had black edges on
  their rims instead, for which the blue and the black had to be lighter.
- For a while the barrels had a belly, as real ones do. The straight sides were asked
  for, and that they are as wide from the foot to the rim as the belly was, as what is in
  them is larger then. Ones that are as narrow as the rim was were tried too.
- The chests are square. That was asked for: at first they were half as wide again as
  they were deep. In an open one there are five doubloons to be seen, laid like the five
  on a die, and under them others as they fell. As a chest is as deep as that, its lid
  goes up high when it opens. So the staged one is that much further from the card.
- A little of the deck is seen between any two chests that stand on it. That was asked
  for: at first the ones that were side by side ran together, and then there was twice as
  much between them.
- The barrels all but touch. For a while there was as much between them as between the
  chests. Then it was asked for that they are tightly packed, and it is the dark line round
  each that tells it from the next. The red ones are a little further apart from front to
  back than their shape needs, as the silk hangs down there.
- The number by a stack looks like one in what a card costs, with the colour of the resource
  behind it. As it lies over barrels of the same colour, there is a pale line round it. It
  was left open whether the colour is to be behind it or round it. With only a line in
  the colour round something dark it was not told as quickly.
- All the numbers that count resources, by the stacks, on the cards and in the hands, were
  tried in the shapes of those, and as small barrels as well. Then it was asked for that
  nothing is changed but the ones by the draw piles, which have the shape of a card.
- A barrel is only 5 mm across on a phone, and what is in it is to be told there. So
  there are a few large things in each, and nothing that is small. There were
  pearls and cakes of indigo at first, and nobody could make those out.
- The loose end of one of the rolls hangs over the side of the barrel. That was asked
  for. It gives that barrel an outline of its own, and the gold along its edges and
  across its end is what shows that it is cloth. It hangs close to the side, or it would
  go into the barrel before it. There were apples at first. Of seven things to have there
  instead, the rolls were chosen.
- The limes are of a yellowish green. That was asked for: at first they were nearly as green
  as the rim round them, and could hardly be told from it. Darker ones were tried too, but
  those ran together with the dark inside of the barrel.
- The cannonballs are black, and each has a soft shine on it that fades out towards
  its edge, as that is what makes them round. That was chosen out of six ways to light
  them. They have a light of their own for it, which falls on nothing else (`shine` in
  `tool/art/barrels.py`): in that of everything else they were a flat dark grey. There
  were three larger ones for a while, and the eight were asked for again. The rim
  of their crate is as black as can be within its edge, which was asked for as well, and its
  wood is paler than that of the others, for that to be seen.
- The fronts of the cards are whole scenes in the light of the resource, which the
  chart has that things lie on, or the sky and the sea. In the first tier they are
  what a pirate needs (a spyglass, a cutlass, a compass, an hourglass), in the second
  what a ship needs (a cannon, a wheel, a flag, an anchor), and in the third what
  there is out at sea (a galleon, a kraken, an island like a skull, a fort). There is
  a picture of each in the colour of every resource. A card has the one that its id
  gives it. What it gives is shown by the barrel, seen from straight above.
- On the table all the cards have a thin black line round them, whichever resource they are
  of, and where they are held up over the dimmed table a pale one. That was asked for. Black
  is the clearest on the planks, but a black card could not be told from the dimmed table
  without the pale one. At first the black ones had that everywhere, and each of the others
  a dark one of its own colour, which looked odd where a player's reserved cards are side by
  side. All of them were tried with the pale one everywhere, and with the black one. A card
  that is staged has that of the table, and the scores and a deck that is looked through
  have the pale one.
- The backs are of leather with a pattern pressed into it: teal with waves for the
  first tier, brown with a net for the second and aubergine with the stars of a
  compass for the third. The dots are studs of brass.
- The avatars are twelve captains, animals all but one, who is only bones. Twelve
  people were tried as well, and the animals were chosen. Each looks out of a porthole,
  and there is nothing behind them but one plain colour, which is pale for most. That was
  asked for: there were rays at first, before which they were hard to make out on a
  phone. Teeth are in a mouth that is really open, and come out from behind its lips
  (`Mouth` in `tool/art/captains.py`). Laid on the face, as they were at first, they
  looked stuck on.
- All of them come out of their porthole. The yellow plumes of the penguin go over the ring
  and a little beyond it, and so do the six arms of the octopus, the claws of the crab, the
  red scarf of the skeleton, which flies in the wind, and the tusks of the walrus. The hats
  of the dog, the skeleton, the walrus, the puffin, the octopus, the parrot and the turtle,
  with the plumes on the last two, the ears of the cat and of the rat, with the headscarf of
  that, and the fin of the shark go over it at the top. All of those ten are further up than
  at first, the walrus only a little, for its tusks to reach the ring. The dog, the parrot,
  the rat and the penguin are about 10% larger than they were, the cat and the walrus 15%,
  the shark, the turtle, the puffin and the octopus about 20%, and the crab and the skeleton
  5%. The claws of the crab are a little larger again, and the tusks of the walrus a third
  longer. The lowest arms of the octopus end behind the bonuses in a hand, so that they hide
  no number. All of that was asked for. The plumes of the penguin were tried cut off by the
  ring as well, the octopus with only its upper two arms over that, the rat with a tail that
  curled over it, and all of them up to 38% larger, or with only the hat, the ears, the
  claws, the arms, the plumes, the scarf, the tusks or the fin larger.
- The plume of the parrot has a thin black line round it, which was asked for as well, as it
  is nearly of the same yellow as the ring of the player to move. It was chosen out of three
  widths. Those of the penguin have such a line too, half as thick. Where the parrot went
  first, the tag that says so hides some of its plume. The turtle has a new one, a curled
  white one, with the line of the parrot. That is at the right of its hat, where no tag
  hides it. It was tried at the left as well.
- The whiskers of the cat are twice as thick as they were at first, which was asked for as
  well. Before that they could hardly be seen on a phone.
- The patrons are ten of them before the harbour that welcomes them, which is out of
  focus, in a frame of boards with a rope round it and a plate of brass for the points.
  Which one is on which tile is fixed (`VISITORS` in `tool/art/plunder.py`) and means
  nothing, as in Starlight.
- A patron is called a pirate here, and is recruited. That was asked for. The word is only
  seen where a player chooses between several of them: "Ann: recruit one pirate", over a
  button "Recruit". A screen reader says it wherever there is one. It was chosen out of
  three. The others were "choose one pirate" with "Take pirate", which could be taken for a
  capture or for picking an avatar, and "choose who joins your crew" with "Welcome aboard",
  which was too long to be as large on an upright phone. Captains are what the players are.
- The table is the deck of a ship, and its planks go on over the whole screen. That was
  asked for. There was water round it at first, a rail, and a place painted for each
  card, and all of that was too busy. Where a card or a patron is missing there is only a
  faint darker patch, and where the tokens stand there is nothing. For a while the shape
  of each kind was there in paint, to be seen when there were none. That looked odd, and
  there was no need for it once the numbers by the stacks had their colours. Behind the
  set-up screen is a bay, with an island like a skull and two ships.
- The large one of those ships has a dark hull with a golden stripe, a golden rail and black
  flags. That was asked for, and chosen out of seven. At first the stripe was purple and the
  flags were violet, from when violet marked the player to move. Its masts go on above its
  sails, and that is where the flags are, and no rope goes through a sail. Both were asked
  for as well: before, the flags and some of the ropes did, on the cards with that ship too.
  There is one small sail at the bow, before all the others. There were two at first, which
  went through each other, and then one that was nearly twice as large and was too much. An
  even smaller one was tried as well, and so was the ship without any. On an upright screen
  the small ship is far off between the island and the large one, where it is behind none of
  those flags.
- The draw piles stand in a long board of dark wood, which lies across the planks beside
  the market (`Rack`). It has a slot with an edge of brass for each, and one can see a
  little way down into those, where the cards go on into the dark. That was asked for: with
  a plain gap in the planks round each, the piles looked as if they had got half way into
  the floor by accident. The board was chosen out of four ways to mend that. The others
  were a raised frame of wood, a plate of brass and a rope round each slot. For a while
  the piles were at their full height, in low trays of oak. Then it was asked for that they
  stand as they do in the other themes.
- The doubloons are of a bright, strong and golden yellow. That was asked for: at first
  they were a duller gold, and more of an orange. It was chosen out of four, of which one
  was yellower still and one was paler. A fine orange line goes round whatever stands out
  on one, or nobody could make out the skull at the size of a phone. So yellow a metal is
  green with a blue sky in it. Those in the chests are hardly a mirror for that reason.
  The coin on the icon and the ring of the player to move would look flat like that, so
  they are metal and have a warm sky. All brass is duller than that, so that the coins,
  and what is marked with their gold, stand out from it.
- The gold of the doubloons marks the player to move, the button to press and whatever is
  chosen. All of that is made like one of them, with a rim of a lighter yellow that stands
  out, and the button has the deeper one that is in the middle of one. There is a thin
  dark line on either side of the rim, as it could hardly be told from the planks without
  that. The words on the button are dark, as white ones could not be read on it. All of
  that was asked for: at first it was violet, and then gold like the brass round the slots
  of the draw piles. White, turquoise and orange were tried as well. It is not to be taken
  for the wild tokens all the same: those are only ever chests, coins and numbers, never a
  frame or a button.
- What the players use is of dark wood edged with brass, and what comes up over the game
  is a chart of the sea with a rope round it.
- The hands, the buttons and the number of tokens are quieter than that: a brown that
  the planks are seen through, without an edge. An empty symbol in a hand can hardly be
  seen. That was asked for, as the hands were too colourful beside the market.
- What a player has is in the full colour of the resource, and no line goes round the
  number. For a while those colours were duller than anywhere else. When the numbers filled
  the symbols it could not be told at a glance which colour each of them was for.
- Everything is written in cream, in one heavy weight of Cutlass. That is a font that is
  called Skranji, and whose licence keeps that name for the font as it is. In the file
  here there are only the Latin letters, with edges that are not quite as rough. The name
  of the game is in letters that are cut out of the same gold as the doubloons, and there
  is none of those in it. That was asked for: one was tried as the bowl of the "P".
- The icon of the game and what is shown while the page loads go with this theme,
  whichever is chosen.
- The icon is a doubloon in a ring of rope, over clear water. The skull on it is larger
  than on those in the game. It is paler than the gold round it, has dark holes and a wide
  dark line round it, and the gold is darker beside that. It has the shape of the one that
  is there while the page loads, with two wide gaps between its teeth. The rope lies right
  against the coin, which is the larger for it. That was asked for: at first there was only
  the fine line that those in the game have, and two eyes and some teeth were all that one
  could make out of the skull when it was small. It was chosen out of four. In one of the
  others nothing was any larger, one had no rope, and one had a skull of bone on orange.
  A coin with a dark brown middle was tried as well, there and on the loading screen. It was
  the clearest of all, but the gold was preferred, and the loading screen stays as it is.
- In the tab of a browser the doubloon is by itself. It is made in the same way, and the
  skull on it is drawn to be sharp at 16 points across.
- While the page loads, the barrels float on the sea, simply drawn, and a wave goes along
  under them: those of the resources, in their order, and then a doubloon for the wild
  token. Their rims are narrower there than in the game, with wood to be seen inside, and
  the blue one has no light edge. That was asked for: for a while they were drawn like the
  ones in the game.

### Bazaar

A game among merchants, on a printed cloth in a covered market. As in Plunder, each
token is the thing itself: a basket of what they trade in.

- The resources are what is brought there from far away, in baskets of the shapes that
  the resources have: salt in the white one, with a small wooden scoop, the blue flowers
  of the butterfly pea, cardamom in the green one, chillies in the red one and pepper in
  the black one. Without the scoop nobody could tell that it is salt. The wild token is
  a bowl of brass with saffron in it, which pays for any other. Round baskets were tried
  as well, and the shaped ones were chosen.
- A basket is a rope of straw that is laid round and round, plain and in the colour of
  the resource by turns. What is in it is as large as in a barrel of Plunder, for the
  same reason. It is a good deal lower than one of those. The bowls are always open:
  the fifth stands on the rims of the other four.
- The fronts of the cards are whole scenes in the light of the resource, which the cloth
  has that things stand on, or the sky and the sand. In the first tier they are the
  tools of the trade (a mortar, a pair of scales, a sack, an abacus), in the second how
  the goods travel (a camel, a river boat, an elephant, a flying carpet with the baskets
  of the game on it), and in the third where the road leads (a caravan, a harbour, a
  palace, a market at night). There is a picture of each in the colour of every
  resource. A card has the one that its id gives it. What it gives is shown by the
  basket, seen from straight above. All have the same pale line round them, wherever they
  are.
- The backs are glazed tiles: teal with stars of eight points for the first tier,
  terracotta with stars of six for the second and plum with scales for the third. The
  dots are studs of ivory in brass, in the middle of a star or a scale.
- The avatars are twelve merchants from all along the road, animals in what they would
  wear there. Each is before a wall of plaster petals, in a ring of brass that is cut out
  in bows. The patrons are ten of them in the kitchens of palaces, which buy from whoever
  can supply them, in a frame of dark wood with diamonds let into it. Which one is on
  which tile is fixed (`VISITORS` in `tool/art/bazaar.py`) and means nothing, as in
  Starlight.
- The table is a magenta cloth, printed with flowers and with a border of leaves. It lies
  on the flags of the market. A line of golden thread goes round the place for each card
  and patron tile. As in Plunder, nothing marks where the tokens stand. Behind the set-up
  screen is the street of the market in the evening, with its lamps lit. All that the game
  is about stands in front.
- Turquoise, the glaze of the tiles, marks the player to move, the button to press and
  whatever is chosen. The words on that button are dark, as white ones could not be read
  on it. The backs of the first tier are a good deal duller than that. What the players
  use is of dark red lacquer edged with brass, and what comes up over the game is a cloth
  with leaves woven into it and beads of ivory round it.
- Everything is written in cream, in Lalezar, which has only one weight. Its letters are
  small for their size, so those in the file here are larger (`tool/art/font.py`). As in
  the others, only the Latin ones are there. The name of the game is in letters of ivory
  with an edge of brass, and has the bowl of saffron in it.

### Prototype

The dummy style that there was while the game was being made. It is kept as it
was, for looking at the game with nothing printed on it.

- Everything but the resources, the backs of the cards and the points on them
  is drawn without colour. White marks the player to move, by the frame of
  their hand and their avatar, and the button to press: the white resource is
  only ever a token, a chip, a shape or a tinge of a card, never a frame or a
  button.
- A token has a border in its colour and within it its shape, in its colour, on
  a grey that is the same for all. The gold one is a square, and the white one
  has the shape that white had at first: a triangle standing on its point,
  with the other two corners cut off. The side of a black token is lighter
  than its border, where that of any other is darker.
- A card is tinged all over with the colour it gives, a little lighter in the
  strip along its top. Its points are in light yellow with a black line round
  them.
- The backs of the cards are green for the first tier, yellow for the second
  and blue for the third, with white dots. They are duller than the colours of
  the resources, and each is a little off: the green towards yellow, the yellow
  towards orange and the blue towards green.
- The figures on the symbols for tokens and bonuses are white on every colour,
  with a black line round each on white and gold, where they could not be read
  without.
- The avatars are stand-ins.

## Code

- `lib/game/` is plain Dart with no Flutter imports. A `GameState` never
  changes: `Rules.apply(state, move)` returns the next one, and `Rules.whyNot`
  is the one place that decides whether a move is allowed. New rules go there,
  each with a test.
- `lib/ui/` draws a `GameState`. `GameController` holds the state and what
  belongs to the turn in progress: whatever is in the staging area, whether a
  card there is to be reserved although it could be bought (`reserving`), and
  what is out to be looked at: somebody's reserved cards (`reservedOf`), a
  deck (`showingDeck`) or the scores, and never two of them at once. It
  works out which moves the buttons there would make (`takeMove`, `buyMove`,
  `reserveMove`, each null while the rules do not allow it), and clears all of
  it when a move is made. It also holds how the game stood when the last turn
  began, for as long as that turn can be taken back (`undo`).
- To the rules, handing tokens back is a move of its own, with a state
  between the two (`Phase.returnTokens`). The controller does not let that
  state out: `play` keeps it aside (`handingBack`) while `state` stays as it
  was, and makes both moves at once when the second is played.
  `cancelHandBack` drops it. A game kept by an earlier version may still be
  in that state, and is then gone on with from there, without a "Cancel".
- `app.dart` says which screen is on show. There are no routes. `OneTab`
  shows the app in the tab that has the game, and `_Flow` inside it moves
  between the set-up screen and the game. A screen is handed what to call
  when it is done with (`onStart`, `onLeave`). Inside the
  game, a sheet is on show because of how the game stands; inside the set-up
  screen, the avatars are while one is being picked.
- The invitation to full screen is laid over whichever screen is on show
  (`_Flow._invitation`). The screen stays as it is underneath, and nothing
  of it can be tapped or is read out meanwhile. The page listens for full
  screen coming and going, which the browser may do at any time.
- Whether full screen is on offer is one rule, `Immersive.offersFullScreen`:
  this is a phone or tablet, its browser can go full screen, and the page is
  not full screen. The invitation and the button in the corner both go by
  it.
- In the Android app it never is (`NoImmersive`). There the bars at the edges of
  the screen are put away by `MainActivity`, and the manifest is what keeps it
  on its side. Those two are all that is the app's alone: nothing in `lib/` asks
  whether it is in the app.
- What asks for a refresh is in `web/index.html`, and is all HTML: the game has no part in
  it and knows nothing of it. It comes up when what the game is drawn with is lost
  (`webglcontextlost`), when a file of the page is no longer there (404), as every file has
  another name once it is changed, or when something has gone wrong and nothing has been
  drawn five seconds later.
- What keeps a finger from switching the accessibility tree on is there too, and is a few
  lines of CSS. Flutter builds that tree only once it is asked to. On a phone, what is asked
  lies over the whole page, unseen (`flt-semantics-placeholder`). A tap within a point of
  its exact middle counts as asking, as that is where a screen reader taps, for the first
  twenty things that a finger does, which are three or four taps. On the invitation that
  point is in the button for full screen. The page makes it one point large and puts it off
  the screen, as Flutter has it on a computer. That names a thing of the engine's, which
  the next Flutter may call something else. The browser check taps there, to see.
- The invitation is also where a page offers the app. Whether it does is
  `AndroidApp.isOffered`, which goes by the page being in a browser on Android.
  `AndroidApp.download` opens the address of the newest release in a frame that
  is not seen. So the page goes nowhere, and a phone that has the app of GitHub
  on it does not open that instead.
- The button for full screen in the corner is each screen's own. The set-up
  screen and the avatars are handed what makes the page full screen
  (`onFullScreen`), or nothing while that is not on offer, so that they know
  nothing of the platform. The game has `Immersive` itself. It tells the
  layout how many buttons there are in its corner (`cornerCount`), and gets a
  place for each (`BoardLayout.corner`), the last one furthest right. They change
  nothing about the table: should there be too little room beside the cards or a patron,
  they are narrower. Only on an upright phone, where all the patrons share the width with
  them, one button more can make these and the cards a little smaller.
- `FinalRoundNotice` announces the final round. It goes by the game changing
  while it is on show, so a game that is come back to does not announce it
  again, though the hands still say who has finished. That is a rule
  (`GameState.hasFinished`), and needs nothing kept.
- Which place each player is in is a rule as well (`Rules.places`), and
  `Rules.winners` goes by it. Whether the notice of the end has been put
  aside is only the screen's business (`_lookingBack` in `game_screen.dart`)
  and is not kept.
- The screens with only a few words on them are in `notices.dart`, both in
  the one frame: the invitation, and what a second tab says. Their buttons
  are the `BoardButton` of every other screen.
- A theme is a `Look` in the code (`lib/ui/looks/`), as Flutter has a `Theme`
  of its own. The widgets say where everything is, how large it is and what it
  does. The look draws what is under the words and figures, each thing in the
  room it is given, and says which colour to write in. No widget has a colour
  of its own, but for the black of the shadows. `lookOf(context)` is the look
  that everything there has. What more than one of them draws with is in
  `brushes.dart`.
- To add a theme, write another subclass of `Look` and put it in the list in
  `looks.dart`. It is then among those that the cog brings up, and the choice
  of it is kept, under its `id`, which is never to change after that. The first
  in the list is what a first visit gets: should that be another one, the icon
  and what `web/index.html` shows while the page loads have to go with it, and so
  has the colour that there is behind that (`Look.ground`), which is in
  `web/manifest.json` and in `styles.xml` of the Android app as well. Any
  pictures and letters of its own go into a folder under `assets/looks`, which
  has to be named in `pubspec.yaml`. `looks_test.dart` has a list of the looks
  too, and sees to it that what is written can be read in each. Another test
  goes through the screens in each of them, and fails if anything is in another
  place than in the others, or is called something else (`the looks` in
  `app_test.dart`). Of those with clusters only what is not on the table is compared.
- A look that is light has to say so (`Look.brightness`), for the few parts
  that come with Flutter to go with it. What is dimmed is laid under something
  light then (`Look.dimming`), as there are words on that.
- A look can also be made out of another, as `Ultraviolet` is out of
  `Starlight`: it is a subclass of it that has other colours for one of the
  lamps (`lampOf`), for the light of the board (`board`) and for one of the
  backs (`backOf`). Its folder has only the pictures that differ, each with the
  name of the one that it is in the place of. (`glow-black` is in the place of
  none, as only the black light throws no light about.) The rest are the ones
  that `Starlight` has, and are shared with it (`Pictures.over`).
- A look whose tokens are vessels, as they are in Plunder and Bazaar, is a
  `VesselLook`. That draws everything, and the look itself says no more than what is its
  own: the colours, which scenes and avatars there are, what is round the table, and what
  the places on it look like. What an avatar has over its ring is a picture by itself,
  which is drawn after that (`overRing`).
- What a resource is called is asked of the look (`Look.wordFor`), as it may
  have another colour there. No label goes by the name that it has in the code.
- So is what a patron is called (`Look.patronWord`), and what is on the sheet where one of
  them is chosen (`Look.patronChoice`).
- So is what the game is called at the head of a screen (`Look.gameName`). The one name
  that it has everywhere else is in `app.dart`, `web/index.html`, `web/manifest.json`,
  the manifest of the Android app and the workflow that releases that.
- A look whose tokens are vessels says how high they are (`Look.statureOf`): up to the
  rim, up to where the next one stands, and in all with the lid open. `Look.vessel`
  draws all of one, sides and all. In a `VesselLook` that is a picture of it as it is
  seen from in front of the table, painted on something flat that lies at the level of
  its rim. Seen through the camera it is upright again. How far that is right goes by
  where it is on the table, from which it is seen more or less from the side
  (`Camera.leanAt`), and one as high as a barrel would soon stand beside its own foot.
  So there are two or three pictures of each kind, for the places that it has on
  screens of every shape, and the nearest is taken (`seenFrom`). The pictures are made
  from there (`SEEN` in `tool/art/barrels.py` and `baskets.py`), so the two lists have
  to be changed together. All of a kind have the same one (`BoardLayout.leanOf`), and
  keep it wherever they go.
- How the clusters are set out goes by how high the tokens are, and by how many there
  are in the set-up of the game. All the ways to do it are in `Clusters`, which measures
  in widths of a token and knows nothing of the screen. Where three of a kind stand, and
  where four do, is there too, for each shape that the resources have (`Cluster._shapes`).
  The wild ones stand as round things do, unless the look says how else
  (`Look.wildFooting`), as Plunder does for its chests and their lids. All of that has
  to be found out again if a barrel, a chest or a basket is changed. Whether any of them
  goes into another can only be told from the models: `tool/art/apart.py` tries that. The
  layout tries all of the ways, in each of those to share out the screen, and takes the
  best balance of the cards and the tokens, in which the cards count for a good deal more
  (`_Search`). Piles are clusters as well, that can be in as many places
  (`Clusters.piles`).
- The patrons need little room in all that. How large they are is found out after it, with
  cards of the size that they have by then (`_Search._withLargerTiles`), so a change there
  never makes a card any smaller. That goes through how many of them are side by side and
  whether the first is beside the buttons in the corner, and takes the best balance of them
  and the tokens (`_Search._balanced`). Of those that are about as good it takes the one that
  lets the cards lie the furthest apart. Over hands along the bottom the cards would leave
  them too little, so there they are nearly as wide as they are to be from the start
  (`_Search.leastTileFor`).
- Beside the market on a phone on its side it goes on from there and looks for such a balance
  once more, with patrons that are to be as wide as a card and tokens that are to be narrower.
  So no patron is ever smaller for that, and nor is a token that is narrower than 20 points
  anyway. Every screen that is lower than 480 points counts as such a phone
  (`BoardLayout._phoneOnSide`). On all others nothing is any different for it.
- After that the tokens are made larger where there are labels on both sides of the stacks
  (`_Search._withLargerTokens`). As the labels may lie over the stacks, these can begin
  nearer to the cards then (`BoardLayout._stacksApart`). Nothing but the tokens is any
  different for it.
- Where the hands are at the left, how large they are goes by the screen and by how many
  play, and by nothing that a look says. That is what makes them the same in all of them.
  Along the bottom they are as large as that if the width lets them, and they are made
  larger when all the rest is settled, if there is height to spare for it
  (`_Search._withLargerHands`). So there they can be a little larger in one than in another.
- Over hands along the bottom the buttons in the corner are low while all of the table is
  worked out (`_Search.cornerIn`), for the patrons to have the room. They are made higher
  right before the hands are made larger (`_Search._withHigherCorner`). No card and no
  patron is any smaller for it, and of the tokens only those that are wider than they are to
  be.
- The ranks of the clusters are far enough apart for nothing to be hidden, if there is room
  for that. If there is not, they are only as much closer as it takes (`Clusters.spread`),
  and never so close that their feet would touch. That is only for tokens that are no wider
  than they are to be (`BoardLayout.closest`), and not for a single column of them, where
  nearly all would be partly hidden.
- A token of a cluster has the place `InPile` like any other, and its level
  says which spot it has: the last ones are on top. One that is to be seen in the middle of
  the others stands nearer than that (`Cluster.standing`). How much nearer goes by where it
  is seen from, which only the layout knows. What is tapped for a cluster is not a box, but
  what is seen of it and a little round that (`BoardLayout.reaches`). That goes by the
  corners of the tokens (`Shade.corners`), and by how many there are of each. The label of
  each (`BoardLayout.countAt`) is over all of them, and counts for its own.
- What can be tapped may be beyond the edge of the table, as the numbers by the draw piles
  are. A `Stack` passes on no tap that is outside of it. So the places to tap are in one of
  their own that does (`_Places` in `game_screen.dart`). Only a widget test shows whether
  a tap gets there. In the browser check the screen reader's tree is on, and the browser
  passes taps on by itself then.
- Which of the labels are at the right is `Clusters.countedRight`. The spots of a stack that
  has it there are in another order, for the last of them to be next to it. Where all the
  labels are is worked out in `_StackCounts`, from what is seen of the stacks while none of
  them is gone, as if there were room everywhere. A line of them that has too little gives
  way as a whole then (`BoardLayout._byStacks`). The search for the best layout knows
  nothing of where they are.
- How far open a wild token is, where it can be shut, is asked of `Motion.openness`,
  and goes by which of them are on their way. There is a picture of the chest for each
  of six steps of that (`LIDS` in `barrels.py`, `lidsOf` in the look).
- What the light in a token throws on the table is a piece by itself
  (`TokenLight`, drawn by `Look.tokenLight`), which goes wherever the token
  does. A `PieceLayer` draws those before all its other pieces, and of a pile
  only that of the top token. In Starlight it is a picture of the light alone
  (`glow-…`), which is added to what is there. How strong the lights are, on
  the tokens and on the cards, is in `make.py`, and the light on a card is in
  the picture of the card, so that it ends where that does.
- How the lights in the tokens go up and down is in `pulse.dart`. Each way is a
  value of `Pulse`, which says how far up the light with some number is after so
  many seconds and knows nothing else. A new way is one more value there, and is
  then in the list. Its name in the code is what the choice is kept under, and
  is never to change. `Lights` is the clock that they go by, and knows how far
  down and up they go (`Lights.reach`) and how quickly they flicker
  (`Lights.flicker`), which the sliders set there and then. It counts the waves
  of a flicker as they come and tells `Pulse` how many there were, so that none
  of them jumps when it is changed how quick they are.
  `Pulsing` has it for all that is under it: there is one round the whole app,
  one round the tokens of each way in the list, and one round each knob that
  says how far they go. A token looks for one only where the look
  has lights (`Look.hasLights`). Its picture has the light at its strongest, and
  `Look.dimToken` lays over it what makes that less, while `Look.tokenLight` is
  told how strong the light on the table is to be. Only these two are drawn
  again when the lights change (`Drawn.again`). In Starlight what is laid over
  it is first another picture of the token (`calm-…`), with its light as it is
  on the cards, the more of it the less strong the light is. From
  `Starlight._calm` on down there is all of that, and the light itself is made
  darker.
- Whether the lights on the cards do so as well is `Lights.cards`. The `Emblem`
  of a card is then drawn by `Look.litEmblem`, together with what it throws
  about, and again whenever the lights change. Nothing else on the card is. In
  Starlight what it throws about is a picture of its own (`gleam-…`), which
  reaches beyond the card and fades out under the strip. Some of that light is
  in the picture of the card already (`Starlight._onCards`). So none is added to
  that at `Starlight._calm`, and the card is then as it is where its light stays
  as it is. From there on up there is ever more of a brighter picture of the
  light over it (`bright-…`).
- The lights are numbered. Those in the tokens have the numbers of their kinds.
  For the ones on the cards it is the place that counts: each in the market has
  its number, and so has each in which a card is held up to be looked at
  (`Place.light`). A card takes the one it has along when it is staged or goes
  into a hand (`Sprite.light`), so that it does not flicker.
- `Drawn` is a widget that is drawn by the look. Whatever the drawing depends
  on besides the look and its size has to be given as `of`: it is only drawn
  again when that changes. `Still` is the same for what is behind everything
  that moves, the backdrop and the table: it is drawn once, into a picture.
- What stays as it is for a while is a picture as well (`Pictured`), which is made again
  when anything in it is to look otherwise. There is one of each hand, deck and number
  at a pile, and one for each card and tile that lies still, with its shadow and its
  sides (`lying`). A pile or a cluster of tokens has two, as its shadow is under all the
  others. A card or a tile that is moving has one of its face alone, as its sides and
  its shadow never look the same for two frames. What has a light that goes up and down
  is in none (`varies`, in `PieceLayer`), as it would have to be made all the time.
- It is a layer that makes such a picture, as that hears of everything that
  changes in it. `Opacity` and `RepaintBoundary` have what is in them drawn again
  by itself, and whatever is above them is never told. No label shows whether a
  picture is up to date, so only a test that looks at the pixels can tell.
- `Lasting` goes round most of what is pictured. What is in it is not even built
  again before what it is made from has changed. All of that has to be given as
  `of`.
- A look draws with pictures (`Pictures`), and has to do without any of them.
  `main` waits for them before it shows anything, but not for ever
  (`Look.readyOrLate`). A network may lose one, and those of a look that has
  just been chosen are still on their way. Everything is drawn again when they
  come. The tests of the whole app have them there from the start, and those of
  single pieces go without.
- Some may come later than the rest, so that is not once and for all: everything is drawn
  again each time that a look has been given something (`Look.fetched`). A look knows
  whether any that it asked for did not come (`Look.isShort`), and asks for those alone
  when it is told to (`Look.again`). The app tells the one that is chosen, the list of
  looks tells all of them when it comes up, and `Retries` tells those that are short of
  something after a while. That goes by `Look.arrivals`, which says when any look has been
  answered, also with nothing. A look that got nothing has nothing drawn again, as all that
  lies still on the table is pictures that would have to be made anew.
- Where more than one picture did not come, one of them is asked for by itself first, and
  the others only if it comes (`Pictures.fetch`). So a network that is still down is asked
  for one thing each time and not for hundreds. The browser check loses a picture on
  purpose, and sees that it is asked for again.
- The pictures of Starlight, Ultraviolet, Homespun, Plunder and Bazaar are made in
  `tool/art`, out of models that are written down in Python and rendered with
  Blender. The pictures themselves are in the repository, so that is only needed for
  changing one. `make.py` makes those of Starlight and Ultraviolet, `homespun.py`
  those of Homespun, `plunder.py` those of Plunder and `bazaar.py` those of Bazaar. Each
  says at its top how it is run, and they share what is in `bench.py`, `kit.py`,
  `grounds.py` and `finish.py`. The last two share a good deal more: the tokens
  (`vessels.py`), the scenes (`voyage.py`) and how figures are modelled (`sculpt.py`). At
  the foot of `make.py` is which pictures Ultraviolet has of its own: one of those that
  is changed for Starlight has to be made for both. The icon of the game is made with
  the pictures of the look that it goes with, so it is in `plunder.py`. `font.py` makes
  the files of letters.
- The pieces on the table are drawn in three steps, each knowing nothing of the
  next. `Arrangement` says where every piece is, in terms of the game: in a
  pile, in a market slot, in a hand. `Motion` is shown each new arrangement and
  sends whatever has changed place on its way, as sprites that travel from one
  place to another. `BoardLayout` says where a place is, from the screen size
  alone (`PanelLayout` does the inside of a hand), and `PieceLayer` draws the
  sprites there. So a new kind of move needs no animation of its own, and a new
  screen shape needs no change to the motion. All that `Motion` asks of the
  layout is how far it is from one place to another (`BoardLayout.wayBetween`),
  as the time on the way goes by that. A turn taken back is one more
  arrangement, and its pieces travel back the same way. Only it moves a card
  from a hand onto a deck, or a patron from a hand into the line, and `Motion`
  has a few lines for each.
- `BoardLayout` lays the table out flat, as on a plan, in the table's own measure.
  `Camera` is what puts the table on the screen: a matrix that takes a point of the
  table, and its height above it, to where it is seen. The look draws the table itself
  through that matrix (`Look.table`), and the places to tap on it are ordinary widgets
  inside one `Transform` with it. A piece is drawn by its top, moved up to its height
  first (`solid`); `solids.dart` draws its sides by drawing its outline again lower
  down, and its shadow is a separate widget on whatever is under it (`shadowOf`). What
  is printed on the pieces comes from `pieces.dart`, and the shapes from `shapes.dart`.
- What stands on the table is drawn in the order of its height (`game_screen.dart`): what
  lies flat (`PieceGroup.onTable`), the draw piles (`DrawPile`), the tokens
  (`PieceGroup.supply`), whatever is staged, and over everything what is on its way. The
  shadows of the last are not drawn with it, as they are under other things
  (`AirShades`): one layer of them is on the table, and one on the draw piles, going up
  the side of those. How a piece is held at some moment, for whatever draws it or its
  shadow, is in `posture.dart`.
- In a `VesselLook` the line round a card goes by whether that is held up over the dimmed
  table (`isHeldUp`, also in `posture.dart`), so it is drawn by itself (`Look.cardLine`). On
  its way back into a hand or a deck a card keeps the one that it had. One that is tapped to
  be staged has the other from when it sets off. In all other looks the line is a part of
  the face of a card (`Look.cardFace`), and is the same wherever that is.
- The shadow of something solid is a `Shade` (`shade.dart`), which goes by the corners of
  the thing and how high they are. It is made of triangles, so nothing is blurred for
  it. How dark all shadows are, those of the cards too, is `Shade.darkness`. A look says
  what the shadow of its tokens is (`Look.tokenShade`). `lightSlant`, in
  `board_layout.dart`, is where the light comes from. The pictures of the barrels and the
  baskets have the same (`SUN` in `tool/art/vessels.py`), so the two have to be changed
  together. Where the table ends is `Look.tableShape`, and `Look.grounded` says that there
  is something under it for a shadow to fall on.
- The shadow of a vessel begins at its foot as that is drawn. All of its picture lies at
  the level of its rim, so its foot is seen a little larger than it is (`footSize` in
  `posture.dart`).
- How far the draw piles stand out of the table is `BoardLayout.deckOut`, which is the same
  for every look. Their slots are a part of the table (`Look.table`), each in the place that
  `BoardLayout.deckSlot` gives it. The back of a pile is `Look.deckFace`. That is
  `Look.cardBack`, laid on three times a hair apart: so much aslant, a thin line on it would
  come out as a row of dots. Over that is how the light falls on it (`Look.deckLight`),
  which is darkest where the card goes into the slot, also while one comes up out of there.
  It loses that as it turns over.
- So no back of a card may have its dots anywhere but in its left half, which a test checks
  for every look. Where a back is a picture they are a part of that. Those that are drawn
  are mostly put there by `tierDots` (`brushes.dart`), which does the same for the cards in
  a hand.
- The number by a draw pile is where `BoardLayout.deckCountAt` says. All three are the same
  way from their piles, and how far that is goes by how much room there is for the nearest.
  It is a part of what is tapped for the pile (`BoardLayout.deckReaches`). A look draws it
  as it does the others, in the shape that it is given, unless it says how else
  (`Look.deckLabel`).
- Where one can look into the slots, as in Plunder, the look says in which part of the
  screen that is (`Look.slotOpening`). `DrawPile` then draws the rest of the cards in there
  as well. In the other themes a slot is only a dark gap, and nothing is drawn below the
  level of the table.
- A table that has no end says so (`Look.endless`) and fills the screen, also beside a
  camera that is let into it, where nothing else is. What dims the table goes as far
  (`Dimness`).
- A place off the table (a symbol in a hand, a spot in the staging area) is a
  rectangle on the screen. Its `Pose` is still on the table, at the point
  seen behind it, with `facing` 1: the piece is drawn flat on the screen
  there, and one on its way between the two is drawn part one way and part
  the other.
- What is staged belongs to a player: `BoardLayout.stages` has the spots for each
  (`StageSpots`), and the places `OnStage` (the card), `WithStaged` (the wild token next
  to it) and `AmongStaged` (one of the three tokens) name the player. The spots are
  fixed for each, and where they are under the hands the same for all. The number of tokens
  has its spot among them. Whether that is in line with the buttons is one rule
  (`_Stage.countsInRow`). The hands go by it as well: where it is not, they have all of the
  height (`_Search.handsIn`). The buttons are the same for everyone (`BoardLayout.buttons`),
  and how high they are goes by which way up the screen is (`_Stage.rowOf`). What counts
  for each is more than what is seen of it (`BoardLayout.reachOf`): down to the edge of the
  screen, but not over anything on the table. `StagingArea` draws the buttons and the
  number. For those in the corner there is `BoardLayout.reachOfCorner`. It goes up to the
  edge of the screen and, where they are low, further down as well: maybe over the edge of
  a patron, which is not for tapping, but never over a card.
- `BoardLayout` knows only the part of the screen that is free of a camera. So it has to be
  told where the middle of the whole screen is, for the button that makes the move.
- `OverTable` is what there is to look at over the table: reserved cards, a
  deck, or the choice of tokens to give back (`HandBack`). It lies over the
  table and the staging area and under the hands, which is why the hands are
  not dimmed. The cards that are out are pieces like all others, in the places
  `OnShow` and `OffDeck`; `OverTable` has only the dimness and the places to
  tap. It does the same for the scores (`GameController.showingScores`).
- A deck that is looked through goes by one number: how many cards are off it
  (`GameController.offDeck`), which is not a whole one while a card is on its
  way. `DeckDrag` changes it with the finger, and draws nothing. Each card off
  the deck has the place `OffDeck`, which says how many places it has gone,
  and `BoardLayout` can say where that is at any point of the way. The motion
  is told with `slide`, which moves the pieces there at once, where `show`
  would send them on their way. Of the cards that are piled up only the top
  one is drawn, as high as the pile.
- The cards and patrons that score are pieces too while they are out, in the
  places `OnScores`: which player's, which group (the tiers and then the
  patrons), and which one of it. Each also carries how many there are in
  every group of every player (`ScoreSpread`), which is all that
  `BoardLayout.scored` goes by to lay them out. They come out of the symbols
  in the hands, which go on counting them, and are marked for it on their way
  back (`Sprite.counted`), so that no number changes.
- What can be tapped, and what is spoken, follows the game at once and does
  not wait for the pieces. The places to tap are see-through and lie under the
  pieces, which let taps through. The exceptions are the things that wait
  for a move to be carried out: the mark of the player to move, whose tokens
  are counted beside what is staged, the button to skip a turn, what is said of the
  final round, and sheets.
- The sheets that come up over the game are in `sheets.dart`: the choice of a
  patron, the end of the game, the menu and the choice of a theme. Each is
  laid out in the one `Sheet`, which fills its share of the screen or keeps a
  shape of its own.
- One of them is up at the most (`_sheet` in `game_screen.dart`). What the
  rules call for (`_calledFor`) comes before what the cog has brought up, and
  puts that away as well. Were it only hidden meanwhile, it would be there
  again once the players have answered.
- Words shrink to fit, each by themselves. Where those on several buttons are to be
  equally large, each of these is told of the words on all of them (`BoardButton.alike`).
- Everything that can be tapped is a `Tappable` with a spoken label. The widget
  tests and `tool/browser_check.js` find things by those labels, so keep them
  meaningful, and change the tests when a label changes.
- Only a hand is otherwise. All of it can be tapped, and no screen reader is told of that.
  What is told is each reserved card in it, which does the same and is for nobody else.
- What every screen uses is in `controls.dart`: `Tappable`, what is behind
  everything (`Backdrop`), text that shrinks to fit (`FitText`) and the button
  (`BoardButton`). `pieces.dart` has only
  what belongs to the game: the faces of the cards, the tokens and the patron
  tiles, and each of them put into words for a screen reader.
- `lib/platform/` holds what depends on the browser or device: full screen, the
  offer of the Android app, what is kept between visits, and the lock that keeps
  the game to one tab (`GameLock`). The browser gives that lock to one tab and
  hands it on when the tab is closed. `OneTab` shows the app in the tab that has
  it.
- The platform only keeps pieces of text, each under a name (`Storage`).
  `Kept`, in `lib/ui/kept.dart`, is the one place that says which names
  there are and how each thing is written down: the players' names and
  avatars, those of whoever sat the last game out, the game, which look was
  chosen, how its lights go, how far, how quickly they flicker, and whether
  those on the cards do. Something new to keep is added there. Its tests spell
  the names and the forms out, because players already have things kept under
  them.
- The game is kept with how it stood when its last turn began
  (`SavedGame`, in `lib/game/save.dart`), the two under the one name, so
  that neither is ever kept without the other. That part may be missing,
  and a game saved before there was undo is read as one with no turn to
  take back. Should it not fit the game, it is dropped and the game is read
  all the same.
- The avatars are not part of the game or of what is kept of it. They are
  kept beside it when a game starts, in the order of its players, so those
  that are there always belong to the game that is there. Where any are
  missing, the players are given the first that nobody has (`avatarsFor`).
- What those have who sit a game out is kept when it starts as well, but under names of
  its own (`Kept.keepOthers`): what they have typed, row by row from the first of them, and
  their avatars. So what is kept of the players means what it always did, and how many
  played is still how many names there are. The set-up screen is handed both
  (`SetupScreen.otherNames`), and hands both on when a game starts.
- Every one of those names begins with `luminor.`, as the game had that name
  when players began to have something kept. That is to stay. A browser keeps such
  things for a whole site, not for one page of it, and every project on
  `arthur-tacca.github.io` is the same site. What lies under any other name
  is not the game's: it is not read, and it is left as it is.
- An expansion should change the state and the rules directly. Nothing is
  abstracted in advance for one.

## Checking a change

- `flutter analyze` and `flutter test` must pass. The deploy runs both and
  stops if either fails.
- After a change to the rules or the data tables, run
  `dart run tool/simulate.dart`. It reports how long games last, where the
  points come from, and whether any game stalls.
- After a change to anything visible, build with the flags in the workflow and
  run `node tool/browser_check.js --shots <folder>`, then look at the
  screenshots. Some moves are filmed as well, eight frames to a sheet: that is
  the way to see pieces on their way, which a screenshot is too slow to catch.
  Add `--game` to play a whole game, and `--js` for the build that browsers
  other than Chromium get. The tightest screen is 780x360 with four players,
  and an upright one such as 412x915 has the hands along the bottom. In a browser that is
  not full screen there is a good deal less height: a Galaxy S22 held upright has about
  360x660, and an iPhone 390x664.
- A change to what a look is asked to draw, or to a widget that it draws for,
  shows in every one of them. Look at the others as well then: with `--look` and
  the id of a look, the browser check does its whole tour in that one.
- Look at any new picture as small as it is on a phone, and as sharp: three
  pixels to a point. That is where one turns out to be too busy.
- Full screen, the landscape lock and the on-screen keyboard cannot be tried
  on a real phone from the cloud environment. Say so when they are touched,
  so that they get tried by hand. A keyboard can be imitated: in a widget
  test with `tester.view.viewInsets`, and in the browser check, which makes
  the visible part of the page shorter the way a keyboard does. At its end
  the browser check also opens the page as a phone would, for the invitation
  to full screen, the button for it and the offer of the Android app, which it
  does not really fetch. That is a phone only in what the page is told: no real
  one is tried. Nor has the message that asks for a refresh been seen on one. The
  browser check takes from a page what it is drawn with, and from another its files.
- The Android app is drawn by another engine (Impeller) than the page is in a
  browser (Skia). After a change to how a look draws, have a test make pictures
  of the same screens with `flutter test --enable-impeller` and without. They are
  to be the same but for the edges, which may be off by a fraction of a point.
- No test is compiled the way that the Android app is, and the compiler makes a
  mistake that only shows there (`tokensOfKind`). So after a change to how the
  pieces move, or another version of Flutter, play some games in a release build
  for Linux as well. That is compiled like the app, and takes neither a phone nor
  an emulator: make it in a copy of the project, after
  `flutter create --platforms linux .` there, and start it with `xvfb-run`.
- After a change to what is in `android/`, or another version of Flutter or of a
  package, try a release build of the app in an emulator: whether it fills the
  screen, what the keyboard does, and whether the game is still there after the
  app has been ended. Try it with a camera let into the screen as well, which
  `cmd overlay enable com.android.internal.display.cutout.emulation.tall` gives
  it. The cloud environment can fetch the Android SDK, from
  `dl.google.com`, and all that is needed for that, but has no hardware support
  for it. It works all the same, only very slowly: with Android 11
  (`system-images;android-30;default;x86_64`), `ANDROID_I_WANT_MY_TCG=yes` in the
  environment and `-accel off -cores 1`, and a build of the app that is for
  `android-x64` alone, in a copy of the project with that in its `abiFilters`.

## Build and deploy

- Every push to `main` deploys to https://arthur-tacca.github.io/luminor/ through
  `.github/workflows/deploy-pages.yml`. After pushing, check that the run
  succeeded and that the set-up screen of the live page shows the new commit id.
- The build flags in the workflow matter (its comments say why). Use the same
  flags when checking a release build locally.
- Flutter is pinned to an exact version in `pubspec.yaml`, which the workflow
  reads. The `luminor` cloud environment's setup script installs the same
  version, so the two have to be changed together.
- The Android app is released by `.github/workflows/release-android.yml`. That
  only runs when it is asked to, by "Run workflow" on the Actions tab, so what is
  on the players' phones stays as it is however much is pushed. The cloud
  environment may not press that button, so whoever asks for a release has to do
  it. The newest release is always at
  https://github.com/arthur-tacca/luminor/releases/latest/download/luminor.apk,
  which is where the page has it from as well (`AndroidApp.address`). So the file is
  to go on being called that.
- Android knows the app by its id, `io.github.arthur_tacca.luminor`, and by the
  key that it is signed with. Both are registered with Google, for the few phones
  that have been let in there, as Android is beginning to refuse what is not.
  Neither is ever to change: a phone would not take the new app for the same one.
- The key is in the repository secret `ANDROID_SIGNING_KEY`. Only two jobs have
  it, one that looks at it before anything is built and one that signs the app
  with it, and those run nothing that comes from elsewhere. Nothing is released
  that is signed with any other key.
- An app that is built anywhere else has another key. A phone does not take that
  in the place of the released one unless that is removed first, with the game
  that it keeps. So give it another `applicationId` before it goes on a phone.

## Things to keep in mind

- The page fills the viewport and never scrolls. Lay each screen out to fit the
  space it is given rather than putting whole screens in scrolling containers.
  The set-up screen is the one exception, because of the keyboard.
- An on-screen keyboard leaves a strip of the screen, on a phone on its side
  hardly higher than one name box. The screen is laid out again in that
  strip, but the browser goes by where the box being typed in is on the page:
  if that is below the strip it shows that part of the page, where nothing is
  drawn, and the player sees black. So whatever takes typing has to be moved
  into the strip (`SetupScreen` does it for the name in hand), and kept the
  same widget when the layout around it changes, or the keyboard goes away.
- Two things say whether the page is full screen: that it asked for it
  (`fullscreenElement`), and the display mode, which is all there is when it was opened
  from the home screen. The browser changes them one after the other, and tells of each by
  itself. So whatever goes by both has to hear of both (`_BrowserImmersive`). Before, it
  heard only of the first, and on a phone the invitation came back only when something else
  had the screen built again. That is just what happens when the display mode is late. It
  was not seen on a phone that it is: in the cloud environment both change at once, so the
  browser check has a stand-in for the display mode that is late.
- Flutter takes the viewport tag of `web/index.html` away when it starts and
  writes its own, keeping only `viewport-fit` from ours. Anything else put
  there is lost, so the browser cannot be told through that tag how to treat
  an on-screen keyboard (`interactive-widget`). And while a name is typed on
  a phone, Flutter goes on drawing at the full height of the page whatever
  the browser does: it takes the keyboard for a part of the page that is
  covered, not for a shorter page.
- What is kept between visits is read only once a tab has the lock, not
  when the page loads: until then another tab may still be changing it.
  Reloading the tab that has the game gives the lock up, so a tab that was
  waiting gets the game and the reloaded one waits.
- Where there is a graphics chip, the browser keeps most pictures of the game in its
  memory. When that is taken away, Flutter gets itself something new to draw on, but not
  the pictures again. It draws nothing in their place and reports no error. Without such a
  chip, as in the cloud environment, they are all still there afterwards. To see it there
  the browser has to be told that it has one (`--use-gl=angle --use-angle=gl-egl
  --ignore-gpu-blocklist --enable-gpu-rasterization`, with `LIBGL_ALWAYS_SOFTWARE=1` and
  `EGL_PLATFORM=surfaceless` in its environment). Then have it end the process that draws
  (`Browser.crashGpuProcess`), and change the size of the page a little.
- With a screen reader on, each thing that is spoken is an element of the
  page in the browser, and the box being typed in is one of them. If that
  element is moved among its neighbours, or put into another, the browser
  takes the focus from it and the keyboard goes away. Flutter orders what is
  spoken by where it lies unless it is told an order, and that order changes
  as things are cut off at the edge when the screen moves. So the set-up
  screen gives its parts, and the rows of its table, an order of their own
  (`_inOrder`), and is put together the same way upright as on its side, so
  that nothing changes what it is in. The browser check has the screen
  reader's tree switched on, so it shows this; a test in the keyboard group
  checks it too.
- Every part of a row of the set-up screen is as high as the box for the
  name, and how high that is depends on the device. The row of a player who
  is not playing has a name box too, faint like the rest of that row, which
  cannot be typed in and is not read out. A test that counts the boxes has
  to ask for those that can be hit.
- Flutter tells the things in a list apart by their place in it. One that
  remembers something begins afresh when there are more or fewer before it than
  there were, unless it has a key. On the game screen the corner has two buttons
  or three, so what comes after them has one (`_overPlaces`). In there nothing
  comes or goes before `FinalRoundNotice` and the choice in `OverTable`, which do
  remember something. It is also all that is built again when a piece sets off or
  arrives.
- Never rely on text being narrow. Build rows from parts that shrink (`FitText`,
  `FittedBox`, `Expanded`). The widget tests use a font much wider than the real
  one and fail on any overflow, at every screen size and number of players.
- The web build runs as WebAssembly in Chromium browsers and as JavaScript
  everywhere else (Firefox, Safari, every browser on iOS). Integers are 64-bit
  in the first and JavaScript numbers in the second, so game logic must not
  rely on integer overflow, on values beyond 2^53, or on `is int` / `is double`
  checks.
- Firefox could be given the WebAssembly build as well (`wasmAllowList`), but the
  game was a good deal slower with it when that was tried, on a computer without a
  graphics chip. The code itself is quicker then, but Firefox takes long to hand
  over each frame (`transferToImageBitmap`), which the other build does without.
- A browser keeps the icon that it has for an address for a long time. When the
  ones for its tab are changed, give them other names as well (`plunder.py` and
  `web/index.html`), or whoever has been here before goes on seeing the old one.
- Use only Latin text and icons from the bundled Material icon font. Any other
  symbol makes Flutter fetch a font from another site at run time;
  `tool/browser_check.js` reports such requests.
- In a browser the whole screen is drawn again for every frame in which
  anything moves, and on a phone that is most of the work there is. So what
  never moves is a `Still`, what stays as it is for a while a `Pictured`, and a
  look blurs nothing that is on show during a game: light and shade that spread
  are drawn as triangles whose colours fade (`spread` in `brushes.dart`), and any
  other blur is already in the pictures. Only the shadows of the pieces are
  blurred as they move. Pictures of those would be right for no more than one
  height and one place, and would save next to nothing.
- For the same reason nothing that goes on for ever is to be an animation, which
  has the screen drawn 60 times a second for as long as the game is open.
  `Lights` has a timer instead, and has something drawn only when a light that is
  on show has changed by a few in 255. As far as they go at first, nobody can
  see a step in that. With those on the cards there is always one of so many
  that is quick, so then it never does that two ticks in a row.
  That comes to about 15 times a second for the liveliest ways, and 3 for
  "Rarely". Only "Flickering" takes up to 30, as its wave would be jagged with
  fewer. It stands still while there is no token on show, and while the page
  is not. Where the screen takes long to draw, the steps are fewer and larger,
  so that about two thirds of the time are left for everything else. A page
  that is always busy hears of every tap too late.
- While the lights go up and down, `pumpAndSettle` waits in vain for
  everything to come to rest. So in the tests of the whole app they are steady
  (`pumpApp`, and `opened` for what comes out of a storage), unless a test asks
  for something else. It then has to `pump` for as long as it needs. In the
  browser check they are steady too, but for the step that is about them, as
  the cloud environment has no graphics chip and is very slow to draw anything.
- To have a picture on something, draw the shape of that with the picture as
  its paint (`Pictures.on`). Cut out with a clip instead, it has rough edges
  wherever it is seen at an angle, and costs more.
- A `GestureDetector` that is only there to swallow taps needs
  `excludeFromSemantics: true`. Without it, everything inside becomes one
  spoken button.
- With the accessibility tree on, the browser passes a tap on to whatever is spoken where
  it lands, and goes by the boxes of that. The game's own places to tap are not asked. Those
  for the stacks of tokens are shapes (`BoardLayout.reaches`), and the boxes of those lie
  over each other where one stack is seen before another. A tap there takes from the stack
  whose box is on top. So it is for the browser check. For somebody with a real screen
  reader it has not been tried. Should that be mended, the number of each stack is a box
  that is its own alone.
- Do not count on hearing the end of a press. A widget that stops listening
  during a press is never told that the finger was lifted. The cog is all that
  is ever held down now, and it does what it does as soon as it has been held
  for long enough. Should something else be, whatever the press switches on
  must also be switched off by the move that ends its purpose.
- What the app keeps goes through a package that looks for its Java classes by
  their names (`shared_preferences_android`), and a release build leaves out all
  that nothing seems to use. So whether something is kept can only be told from
  a release build, not from one for debugging.
- Gradle fetches much from Maven Central when it builds the app for the first
  time, and that may turn the cloud environment away for asking too often (429).
  Google has a copy: name
  `https://maven-central.storage-download.googleapis.com/maven2/` as a repository
  before it, in an init script outside the project.
- Nor count on hearing of a press in time. A slow device may hear that a finger
  came down only after it was lifted, and Flutter then takes that for a tap. So
  the cog goes by when the two happened as well (`_Holdable` in
  `controls.dart`). Otherwise only the menu would come up there, and nobody could
  get to where the lights are steadied. With a screen reader on, that does not
  help: the browser's own click is passed on then, without the time.
- Where a reserved card is in a hand depends on how many are there
  (`PanelLayout.reserved`), and so its place says that too (`HeldReserved`).
  Those that are staged or out to be looked at are not there
  (`Arrangement.fanOf`), and the others close up. A card still on its way in
  has its place kept for it. A screen reader is told of every card a player
  has reserved, wherever it is at the moment.
- Pieces fly to where the layout says a symbol is, so nothing may shift what
  is inside a hand's panel. A `Container` with a border pushes its child in by
  the width of the border; the panels use a `DecoratedBox`, which does not.
- A place on the table is not a place on the screen. Go through the camera
  (`project`, `unproject`, `scaleAt`) to get from one to the other; a hand's
  symbol, which is on the screen, is reached by a piece at the point of the
  table that is seen there.
- Whatever stands up near the edge of the table is seen leaning outward, and
  a high pile is seen beyond where it stands. Leave room for that at the
  edges, and make a pile's place to tap reach as far as the pile is seen.
- On a phone on its side, height is what there is least of. Whatever is put
  above or below the table makes every card smaller. So there is nothing but the row of
  the buttons, which was asked for. On an upright phone it is the width at first, but the
  height as well where the browser keeps much of that, as it does on an iPhone.
- In a widget test, `labelled` goes on finding what was read out before and
  has since been covered by a notice laid over it. To check that something
  is no longer read out, go by `spoken`, which gives what a screen reader is
  given at that moment.
- More than one thing can be labelled "Full screen" at once: the button in
  the corner of a screen, and the one on the invitation or the menu laid
  over that screen. Only the one on top is read out, but `labelled` can find
  both. `over` finds the one on what is laid over the screen, and `tapOver`
  taps it.
- In a widget test, a tap that does not reach what it names fails the test
  (`flutter_test_config.dart`), where Flutter would only warn of it. The reserved cards in
  a hand are the exception (`tapReserved`), as a finger that is on one taps the hand.
- A widget test that taps and then pumps once sees the game changed but the
  pieces not yet moved. Use `pumpAndSettle` to see the table at rest. The
  browser check waits for a move to be carried out by watching for the mark of
  the player to move to pass on, or for a sheet to come up. A sheet hides the
  hands from screen readers, so while one is up, whose move it is has to be
  read from the sheet.
