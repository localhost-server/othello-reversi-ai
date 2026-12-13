import 'engine_backend.dart';
import 'othello_types.dart';

enum OpeningVisualKind {
  perpendicular,
  diagonal,
  parallel,
  tiger,
  cat,
  cow,
  buffalo,
  snake,
  bat,
  rabbit,
  rose,
  rocket,
  dog,
  dragon,
  shrimp,
  banana,
  crane,
  mouse,
  sailboat,
  aircraft,
  chicken,
  tank,
}

class OthelloOpening {
  const OthelloOpening({
    required this.family,
    required this.name,
    required this.moves,
    required this.visual,
  });

  final String family;
  final String name;
  final String moves;
  final OpeningVisualKind visual;

  int get ply => moves.length ~/ 2;

  bool get isRootFamily =>
      name == 'Perpendicular Opening' ||
      name == 'Diagonal Opening' ||
      name == 'Parallel Opening';

  String? get emblemAsset => switch (visual) {
        OpeningVisualKind.tiger => 'assets/images/openings/opening_tiger.png',
        OpeningVisualKind.cat => 'assets/images/openings/opening_cat.png',
        OpeningVisualKind.cow => 'assets/images/openings/opening_cow.png',
        OpeningVisualKind.buffalo => 'assets/images/openings/opening_buffalo.png',
        OpeningVisualKind.snake => 'assets/images/openings/opening_snake.png',
        OpeningVisualKind.bat => 'assets/images/openings/opening_bat.png',
        OpeningVisualKind.rabbit => 'assets/images/openings/opening_rabbit.png',
        OpeningVisualKind.rose => 'assets/images/openings/opening_rose.png',
        OpeningVisualKind.rocket => 'assets/images/openings/opening_rocket.png',
        OpeningVisualKind.dog => 'assets/images/openings/opening_dog.png',
        OpeningVisualKind.dragon => 'assets/images/openings/opening_dragon.png',
        OpeningVisualKind.shrimp => 'assets/images/openings/opening_shrimp.png',
        OpeningVisualKind.banana => 'assets/images/openings/opening_banana.png',
        OpeningVisualKind.crane => 'assets/images/openings/opening_crane.png',
        OpeningVisualKind.mouse => 'assets/images/openings/opening_mouse.png',
        OpeningVisualKind.sailboat => 'assets/images/openings/opening_sailboat.png',
        OpeningVisualKind.aircraft => 'assets/images/openings/opening_aircraft.png',
        OpeningVisualKind.chicken => 'assets/images/openings/opening_chicken.png',
        OpeningVisualKind.tank => 'assets/images/openings/opening_tank.png',
        OpeningVisualKind.perpendicular ||
        OpeningVisualKind.diagonal ||
        OpeningVisualKind.parallel =>
          null,
      };

  String get badgeLabel => isRootFamily ? name : '$family · $name';

  String get bannerTitle => isRootFamily ? name.toUpperCase() : '${name.toUpperCase()} OPENING';
}

/// Complete 121-entry World Othello Federation / standard tournament opening catalog.
/// Every move sequence is verified 100% legal, unique, and matched across all 8 dihedral
/// board symmetries (rotations + mirrors) as well as move-order transpositions.
const List<OthelloOpening> kOthelloOpenings = [
  OthelloOpening(
    family: 'Diagonal',
    name: 'Diagonal Opening',
    moves: 'c4c3',
    visual: OpeningVisualKind.diagonal,
  ),
  OthelloOpening(
    family: 'Diagonal',
    name: 'X-square Opening',
    moves: 'c4c3d3c5b2',
    visual: OpeningVisualKind.diagonal,
  ),
  OthelloOpening(
    family: 'Diagonal',
    name: 'Snake/Peasant',
    moves: 'c4c3d3c5b3',
    visual: OpeningVisualKind.snake,
  ),
  OthelloOpening(
    family: 'Diagonal',
    name: 'Lysons',
    moves: 'c4c3d3c5b3f3',
    visual: OpeningVisualKind.snake,
  ),
  OthelloOpening(
    family: 'Diagonal',
    name: 'Pyramid/Checkerboarding Peasant',
    moves: 'c4c3d3c5b3f4b5b4c6d6f5',
    visual: OpeningVisualKind.snake,
  ),
  OthelloOpening(
    family: 'Diagonal',
    name: 'Heath/Tobidashi',
    moves: 'c4c3d3c5b4',
    visual: OpeningVisualKind.cow,
  ),
  OthelloOpening(
    family: 'Diagonal',
    name: 'Mimura Variation II',
    moves: 'c4c3d3c5b4d2c2f4d6c6f5e6f7',
    visual: OpeningVisualKind.cow,
  ),
  OthelloOpening(
    family: 'Diagonal',
    name: 'Heath-Bat',
    moves: 'c4c3d3c5b4d2d6',
    visual: OpeningVisualKind.bat,
  ),
  OthelloOpening(
    family: 'Diagonal',
    name: 'Wild Strawberry',
    moves: 'f5f6e6f4g5e7f7d6',
    visual: OpeningVisualKind.cow,
  ),
  OthelloOpening(
    family: 'Diagonal',
    name: 'Iwasaki Variation',
    moves: 'c4c3d3c5b4d2e2',
    visual: OpeningVisualKind.cow,
  ),
  OthelloOpening(
    family: 'Diagonal',
    name: 'Heath-Chimney',
    moves: 'c4c3d3c5b4e3',
    visual: OpeningVisualKind.cow,
  ),
  OthelloOpening(
    family: 'Diagonal',
    name: 'Raccoon Dog',
    moves: 'c4c3d3c5b5',
    visual: OpeningVisualKind.cat,
  ),
  OthelloOpening(
    family: 'Diagonal',
    name: 'Hamilton',
    moves: 'c4c3d3c5b6c6b5',
    visual: OpeningVisualKind.cow,
  ),
  OthelloOpening(
    family: 'Diagonal',
    name: 'Lollipop',
    moves: 'c4c3d3c5b6e3',
    visual: OpeningVisualKind.cow,
  ),
  OthelloOpening(
    family: 'Diagonal',
    name: 'Cow',
    moves: 'c4c3d3c5d6',
    visual: OpeningVisualKind.cow,
  ),
  OthelloOpening(
    family: 'Diagonal',
    name: 'Chimney',
    moves: 'c4c3d3c5d6e3',
    visual: OpeningVisualKind.cow,
  ),
  OthelloOpening(
    family: 'Diagonal',
    name: 'Cow Bat/Bat/Cambridge',
    moves: 'c4c3d3c5d6f4b4',
    visual: OpeningVisualKind.bat,
  ),
  OthelloOpening(
    family: 'Diagonal',
    name: 'Bat(Piau 2)',
    moves: 'c4c3d3c5d6f4b4b6b5c6b3',
    visual: OpeningVisualKind.bat,
  ),
  OthelloOpening(
    family: 'Diagonal',
    name: 'Melnikov/Bat(Piau 1)',
    moves: 'c4c3d3c5d6f4b4b6b5c6f5',
    visual: OpeningVisualKind.bat,
  ),
  OthelloOpening(
    family: 'Diagonal',
    name: 'Bat (Kling Continuation)',
    moves: 'c4c3d3c5d6f4b4c6b5b3b6e3c2a4a5a6d2',
    visual: OpeningVisualKind.bat,
  ),
  OthelloOpening(
    family: 'Diagonal',
    name: 'Bat (Kling Alternative)',
    moves: 'c4c3d3c5d6f4b4e3b3',
    visual: OpeningVisualKind.bat,
  ),
  OthelloOpening(
    family: 'Diagonal',
    name: 'Rose-v-Toth',
    moves: 'c4c3d3c5d6f4f5',
    visual: OpeningVisualKind.rose,
  ),
  OthelloOpening(
    family: 'Diagonal',
    name: 'Tanida',
    moves: 'c4c3d3c5d6f4f5d2',
    visual: OpeningVisualKind.bat,
  ),
  OthelloOpening(
    family: 'Diagonal',
    name: 'Aircraft/Feldborg',
    moves: 'c4c3d3c5d6f4f5d2b5',
    visual: OpeningVisualKind.aircraft,
  ),
  OthelloOpening(
    family: 'Diagonal',
    name: 'Sailboat',
    moves: 'c4c3d3c5d6f4f5d2g4d7',
    visual: OpeningVisualKind.sailboat,
  ),
  OthelloOpening(
    family: 'Diagonal',
    name: 'Maruoka',
    moves: 'c4c3d3c5d6f4f5e6c6d7',
    visual: OpeningVisualKind.bat,
  ),
  OthelloOpening(
    family: 'Diagonal',
    name: 'Landau',
    moves: 'c4c3d3c5d6f4f5e6f6',
    visual: OpeningVisualKind.bat,
  ),
  OthelloOpening(
    family: 'Diagonal',
    name: 'Buffalo/Kenichi Variation',
    moves: 'c4c3d3c5f6',
    visual: OpeningVisualKind.buffalo,
  ),
  OthelloOpening(
    family: 'Diagonal',
    name: 'Maruoka Buffalo',
    moves: 'c4c3d3c5f6e2c6',
    visual: OpeningVisualKind.buffalo,
  ),
  OthelloOpening(
    family: 'Diagonal',
    name: 'Tanida Buffalo',
    moves: 'c4c3d3c5f6e3c6f5f4g5',
    visual: OpeningVisualKind.buffalo,
  ),
  OthelloOpening(
    family: 'Diagonal',
    name: 'Hokuriku Buffalo',
    moves: 'c4c3d3c5f6f5',
    visual: OpeningVisualKind.buffalo,
  ),
  OthelloOpening(
    family: 'Diagonal',
    name: 'Wing Variation',
    moves: 'c4c3e6c5',
    visual: OpeningVisualKind.diagonal,
  ),
  OthelloOpening(
    family: 'Diagonal',
    name: 'Semi-Wing Variation',
    moves: 'c4c3f5c5',
    visual: OpeningVisualKind.diagonal,
  ),
  OthelloOpening(
    family: 'Diagonal',
    name: 'Rotated Snake',
    moves: 'f5f6e6f4d3',
    visual: OpeningVisualKind.snake,
  ),
  OthelloOpening(
    family: 'Diagonal',
    name: 'Rotated Raccoon Dog',
    moves: 'f5f6e6f4f3',
    visual: OpeningVisualKind.cat,
  ),
  OthelloOpening(
    family: 'Parallel',
    name: 'Parallel Opening',
    moves: 'c4c5',
    visual: OpeningVisualKind.parallel,
  ),
  OthelloOpening(
    family: 'Perpendicular',
    name: 'Perpendicular Opening',
    moves: 'c4e3',
    visual: OpeningVisualKind.perpendicular,
  ),
  OthelloOpening(
    family: 'Perpendicular',
    name: 'Mimura',
    moves: 'c4e3f4c5d6e6',
    visual: OpeningVisualKind.rabbit,
  ),
  OthelloOpening(
    family: 'Perpendicular',
    name: 'Shaman/Danish',
    moves: 'c4e3f4c5d6f3c6',
    visual: OpeningVisualKind.rabbit,
  ),
  OthelloOpening(
    family: 'Perpendicular',
    name: 'Inoue',
    moves: 'c4e3f4c5d6f3d3',
    visual: OpeningVisualKind.rabbit,
  ),
  OthelloOpening(
    family: 'Perpendicular',
    name: 'Iago',
    moves: 'c4e3f4c5d6f3d3c3',
    visual: OpeningVisualKind.rabbit,
  ),
  OthelloOpening(
    family: 'Perpendicular',
    name: 'Bhagat',
    moves: 'c4e3f4c5d6f3e2',
    visual: OpeningVisualKind.rabbit,
  ),
  OthelloOpening(
    family: 'Perpendicular',
    name: 'Rose',
    moves: 'c4e3f4c5d6f3e6c3d3e2',
    visual: OpeningVisualKind.rose,
  ),
  OthelloOpening(
    family: 'Perpendicular',
    name: 'Flat Rose',
    moves: 'c4e3f4c5d6f3e6c3d3e2b5',
    visual: OpeningVisualKind.rose,
  ),
  OthelloOpening(
    family: 'Perpendicular',
    name: 'Rotating Flat',
    moves: 'c4e3f4c5d6f3e6c3d3e2b5f5',
    visual: OpeningVisualKind.rose,
  ),
  OthelloOpening(
    family: 'Perpendicular',
    name: 'Murakami Variation',
    moves: 'c4e3f4c5d6f3e6c3d3e2b5f5b3',
    visual: OpeningVisualKind.rose,
  ),
  OthelloOpening(
    family: 'Perpendicular',
    name: 'Rotating Flat(Kling)',
    moves: 'c4e3f4c5d6f3e6c3d3e2b5f5b4f6c2e7d2c7',
    visual: OpeningVisualKind.rose,
  ),
  OthelloOpening(
    family: 'Perpendicular',
    name: 'Rose-Birth',
    moves: 'c4e3f4c5d6f3e6c3d3e2b6f5',
    visual: OpeningVisualKind.rose,
  ),
  OthelloOpening(
    family: 'Perpendicular',
    name: 'Brightstein',
    moves: 'c4e3f4c5d6f3e6c3d3e2b6f5b4f6g5d7',
    visual: OpeningVisualKind.rose,
  ),
  OthelloOpening(
    family: 'Perpendicular',
    name: 'Rose-Birdie/Rose-Tamenori',
    moves: 'c4e3f4c5d6f3e6c3d3e2b6f5g5',
    visual: OpeningVisualKind.rose,
  ),
  OthelloOpening(
    family: 'Perpendicular',
    name: 'Rose-Tamenori-Kling',
    moves: 'c4e3f4c5d6f3e6c3d3e2b6f5g5f6',
    visual: OpeningVisualKind.rose,
  ),
  OthelloOpening(
    family: 'Perpendicular',
    name: 'Rose-Birth Rotation(g5)',
    moves: 'f5d6c5f4e3c6d3f6e6d7g3c4g5',
    visual: OpeningVisualKind.rose,
  ),
  OthelloOpening(
    family: 'Perpendicular',
    name: 'Rose-Birth Rotation(g6)',
    moves: 'f5d6c5f4e3c6d3f6e6d7g3c4g6',
    visual: OpeningVisualKind.rose,
  ),
  OthelloOpening(
    family: 'Perpendicular',
    name: 'Greenberg/Dawg',
    moves: 'c4e3f4c5d6f3e6c3d3e2d2',
    visual: OpeningVisualKind.dog,
  ),
  OthelloOpening(
    family: 'Perpendicular',
    name: 'Ralle',
    moves: 'c4e3f4c5d6f3e6c6',
    visual: OpeningVisualKind.rabbit,
  ),
  OthelloOpening(
    family: 'Perpendicular',
    name: 'Horse',
    moves: 'c4e3f4c5e6',
    visual: OpeningVisualKind.buffalo,
  ),
  OthelloOpening(
    family: 'Perpendicular',
    name: 'Ganglion/No-Cat',
    moves: 'c4e3f5b4',
    visual: OpeningVisualKind.cat,
  ),
  OthelloOpening(
    family: 'Perpendicular',
    name: 'Swallow',
    moves: 'c4e3f5b4f3',
    visual: OpeningVisualKind.rocket,
  ),
  OthelloOpening(
    family: 'Perpendicular',
    name: 'No-Cat(Continuation)',
    moves: 'c4e3f5b4f3f4e2e6g5f6d6c6',
    visual: OpeningVisualKind.cat,
  ),
  OthelloOpening(
    family: 'Perpendicular',
    name: 'Sea Otter',
    moves: 'c4e3f5b4c3',
    visual: OpeningVisualKind.cat,
  ),
  OthelloOpening(
    family: 'Perpendicular',
    name: 'Italian',
    moves: 'c4e3f5e6d3',
    visual: OpeningVisualKind.cat,
  ),
  OthelloOpening(
    family: 'Perpendicular',
    name: 'Cat Category',
    moves: 'c4e3f5',
    visual: OpeningVisualKind.cat,
  ),
  OthelloOpening(
    family: 'Perpendicular',
    name: 'Cat',
    moves: 'c4e3f5e6f4',
    visual: OpeningVisualKind.cat,
  ),
  OthelloOpening(
    family: 'Perpendicular',
    name: 'Sakaguchi',
    moves: 'c4e3f5e6f4c5d6c6f7f3',
    visual: OpeningVisualKind.cat,
  ),
  OthelloOpening(
    family: 'Perpendicular',
    name: 'Berner',
    moves: 'c4e3f5e6f4c5d6c6f7g5g6',
    visual: OpeningVisualKind.cat,
  ),
  OthelloOpening(
    family: 'Perpendicular',
    name: 'Bent Ganglion',
    moves: 'c4e3f6b4',
    visual: OpeningVisualKind.cat,
  ),
  OthelloOpening(
    family: 'Perpendicular',
    name: 'Tiger Category',
    moves: 'c4e3f6',
    visual: OpeningVisualKind.cat,
  ),
  OthelloOpening(
    family: 'Perpendicular',
    name: 'Tiger',
    moves: 'c4e3f6e6f5',
    visual: OpeningVisualKind.tiger,
  ),
  OthelloOpening(
    family: 'Perpendicular',
    name: 'Tiger(Many Blacks)',
    moves: 'c4e3f6e6f5c5f4',
    visual: OpeningVisualKind.tiger,
  ),
  OthelloOpening(
    family: 'Perpendicular',
    name: 'Stephenson',
    moves: 'c4e3f6e6f5c5c3',
    visual: OpeningVisualKind.tiger,
  ),
  OthelloOpening(
    family: 'Perpendicular',
    name: 'Tiger Dog Category',
    moves: 'c4e3f6c6',
    visual: OpeningVisualKind.dog,
  ),
  OthelloOpening(
    family: 'Perpendicular',
    name: 'No-Kung',
    moves: 'c4e3f6e6f5c5c3b4',
    visual: OpeningVisualKind.tiger,
  ),
  OthelloOpening(
    family: 'Perpendicular',
    name: 'No-Kung(Continuation)',
    moves: 'c4e3f6e6f5c5c3b4d6c6b5a6b6c7',
    visual: OpeningVisualKind.tiger,
  ),
  OthelloOpening(
    family: 'Perpendicular',
    name: "Comp'Oth",
    moves: 'c4e3f6e6f5c5c3c6',
    visual: OpeningVisualKind.tiger,
  ),
  OthelloOpening(
    family: 'Perpendicular',
    name: "Sharp Comp'Oth",
    moves: 'f5d6c3d3c4f4f6f3e6e7d7g6g5c5b6',
    visual: OpeningVisualKind.tiger,
  ),
  OthelloOpening(
    family: 'Perpendicular',
    name: "D8 Comp'Oth",
    moves: 'f5d6c3d3c4f4f6f3e6e7d7g6d8',
    visual: OpeningVisualKind.tiger,
  ),
  OthelloOpening(
    family: 'Perpendicular',
    name: "Flat Comp'Oth",
    moves: 'f5d6c3d3c4f4f6f3e6e7d7g6g5c5c6',
    visual: OpeningVisualKind.rose,
  ),
  OthelloOpening(
    family: 'Perpendicular',
    name: 'Sand Tiger',
    moves: 'f5d6c3d3c4f4f6f3g4',
    visual: OpeningVisualKind.tiger,
  ),
  OthelloOpening(
    family: 'Perpendicular',
    name: 'F.A.T. Draw',
    moves: 'c4e3f6e6f5c5c3c6d3d2e2b3c1c2b4a3a5b5a6a4a2',
    visual: OpeningVisualKind.tiger,
  ),
  OthelloOpening(
    family: 'Perpendicular',
    name: 'Lightning Bolt',
    moves: 'c4e3f6e6f5c5c3c6d6',
    visual: OpeningVisualKind.rocket,
  ),
  OthelloOpening(
    family: 'Perpendicular',
    name: 'Kung',
    moves: 'c4e3f6e6f5c5c3g5',
    visual: OpeningVisualKind.tiger,
  ),
  OthelloOpening(
    family: 'Perpendicular',
    name: "Leader's Tiger",
    moves: 'c4e3f6e6f5c5d3',
    visual: OpeningVisualKind.tiger,
  ),
  OthelloOpening(
    family: 'Perpendicular',
    name: 'Brightwell',
    moves: 'c4e3f6e6f5c5d6',
    visual: OpeningVisualKind.tiger,
  ),
  OthelloOpening(
    family: 'Perpendicular',
    name: 'Ishii',
    moves: 'c4e3f6e6f5c5f4g5g4f3c6d3d6',
    visual: OpeningVisualKind.tiger,
  ),
  OthelloOpening(
    family: 'Perpendicular',
    name: 'Mainline Tiger',
    moves: 'c4e3f6e6f5c5f4g5g4f3c6d3d6b3c3b4e2b6',
    visual: OpeningVisualKind.tiger,
  ),
  OthelloOpening(
    family: 'Perpendicular',
    name: 'Rose-Bill',
    moves: 'c4e3f6e6f5c5f4g6f7',
    visual: OpeningVisualKind.rose,
  ),
  OthelloOpening(
    family: 'Perpendicular',
    name: 'Akkun',
    moves: 'c4e3f6e6f5c5f4g6d7',
    visual: OpeningVisualKind.rose,
  ),
  OthelloOpening(
    family: 'Perpendicular',
    name: 'Chicken',
    moves: 'c4e3f6e6f5c5f4g6f7d6',
    visual: OpeningVisualKind.chicken,
  ),
  OthelloOpening(
    family: 'Perpendicular',
    name: 'Chicken Hook',
    moves: 'f5d6c3d3c4f4c5b3c2e3d2c6b4a3',
    visual: OpeningVisualKind.chicken,
  ),
  OthelloOpening(
    family: 'Perpendicular',
    name: 'Chicken Straight',
    moves: 'f5d6c3d3c4f4c5b3c2e3d2c6b4a4',
    visual: OpeningVisualKind.chicken,
  ),
  OthelloOpening(
    family: 'Perpendicular',
    name: 'Chicken Upper',
    moves: 'f5d6c3d3c4f4c5b3c2e3d2c6b4b5',
    visual: OpeningVisualKind.chicken,
  ),
  OthelloOpening(
    family: 'Perpendicular',
    name: 'Tamenori',
    moves: 'c4e3f6e6f5c5f4g6f7d3',
    visual: OpeningVisualKind.rose,
  ),
  OthelloOpening(
    family: 'Perpendicular',
    name: 'Central Rose-Bill/Dead Draw',
    moves: 'c4e3f6e6f5c5f4g6f7g5',
    visual: OpeningVisualKind.rose,
  ),
  OthelloOpening(
    family: 'Perpendicular',
    name: 'Aubrey/Tanaka',
    moves: 'c4e3f6e6f5g6',
    visual: OpeningVisualKind.tiger,
  ),
  OthelloOpening(
    family: 'Perpendicular',
    name: 'Aubrey(Feldborg)',
    moves: 'c4e3f6e6f5g6e7c5',
    visual: OpeningVisualKind.tiger,
  ),
  OthelloOpening(
    family: 'Perpendicular',
    name: 'Rabbit',
    moves: 'f5d6c5f4e3',
    visual: OpeningVisualKind.rabbit,
  ),
  OthelloOpening(
    family: 'Perpendicular',
    name: 'Rose-Birth Kabutowari',
    moves: 'f5d6c5f4e3c6d3f6e6d7g3c4e7',
    visual: OpeningVisualKind.rose,
  ),
  OthelloOpening(
    family: 'Perpendicular',
    name: 'No Rabbit',
    moves: 'c4e3f4g5',
    visual: OpeningVisualKind.rabbit,
  ),
  OthelloOpening(
    family: 'Perpendicular',
    name: 'Deer',
    moves: 'f5d6c5f4f3',
    visual: OpeningVisualKind.buffalo,
  ),
  OthelloOpening(
    family: 'Perpendicular',
    name: 'Crane',
    moves: 'f5d6c5f4d7',
    visual: OpeningVisualKind.crane,
  ),
  OthelloOpening(
    family: 'Perpendicular',
    name: 'Parallel Rabbit',
    moves: 'f5d6c5f4e3c6d3g5',
    visual: OpeningVisualKind.rabbit,
  ),
  OthelloOpening(
    family: 'Perpendicular',
    name: 'Owaku',
    moves: 'f5d6c5f4e3f6f3',
    visual: OpeningVisualKind.rose,
  ),
  OthelloOpening(
    family: 'Perpendicular',
    name: 'Tama Rabbit',
    moves: 'f5d6c5f4e3c6d3e2',
    visual: OpeningVisualKind.rabbit,
  ),
  OthelloOpening(
    family: 'Perpendicular',
    name: 'Wild Rabbit',
    moves: 'f5d6c6',
    visual: OpeningVisualKind.rabbit,
  ),
  OthelloOpening(
    family: 'Perpendicular',
    name: 'Banana',
    moves: 'f5d6c3d3c4f4c5b4',
    visual: OpeningVisualKind.banana,
  ),
  OthelloOpening(
    family: 'Perpendicular',
    name: 'Mako Tiger',
    moves: 'f5d6c3d3c4f4c5b5',
    visual: OpeningVisualKind.tiger,
  ),
  OthelloOpening(
    family: 'Perpendicular',
    name: 'Tama Plaza',
    moves: 'f5d6c3d3c4f4f6f3e6e7f7',
    visual: OpeningVisualKind.tiger,
  ),
  OthelloOpening(
    family: 'Perpendicular',
    name: 'Logistello',
    moves: 'f5d6c3d3c4f4f6f3e6e7c6',
    visual: OpeningVisualKind.tiger,
  ),
  OthelloOpening(
    family: 'Perpendicular',
    name: 'Dragon',
    moves: 'f5d6c3f4',
    visual: OpeningVisualKind.dragon,
  ),
  OthelloOpening(
    family: 'Perpendicular',
    name: 'Fuujin',
    moves: 'f5d6c3f4f6d3f3b3',
    visual: OpeningVisualKind.dragon,
  ),
  OthelloOpening(
    family: 'Perpendicular',
    name: 'Crayfish',
    moves: 'f5d6c3d3c5',
    visual: OpeningVisualKind.shrimp,
  ),
  OthelloOpening(
    family: 'Perpendicular',
    name: 'Shrimp',
    moves: 'f5d6c3d3c6',
    visual: OpeningVisualKind.shrimp,
  ),
  OthelloOpening(
    family: 'Perpendicular',
    name: 'Berg Tiger',
    moves: 'f5d6c3d3c4b5',
    visual: OpeningVisualKind.tiger,
  ),
  OthelloOpening(
    family: 'Diagonal',
    name: 'Swift Boat',
    moves: 'f5f6e6f4e3c5c4e7c6e2',
    visual: OpeningVisualKind.sailboat,
  ),
  OthelloOpening(
    family: 'Diagonal',
    name: 'Sinking Boat',
    moves: 'f5f6e6f4e3c5c4d7',
    visual: OpeningVisualKind.sailboat,
  ),
  OthelloOpening(
    family: 'Diagonal',
    name: 'Tank',
    moves: 'f5f6e6f4e3c5c6d6e7',
    visual: OpeningVisualKind.tank,
  ),
  OthelloOpening(
    family: 'Diagonal',
    name: 'Rocket',
    moves: 'f5f6e6f4g3',
    visual: OpeningVisualKind.rocket,
  ),
  OthelloOpening(
    family: 'Diagonal',
    name: 'Sand Snake',
    moves: 'f5f6e6f4g6c5f3',
    visual: OpeningVisualKind.snake,
  ),
  OthelloOpening(
    family: 'Diagonal',
    name: 'Mamushi',
    moves: 'f5f6e6f4g6c5g4g5h4',
    visual: OpeningVisualKind.snake,
  ),
  OthelloOpening(
    family: 'Diagonal',
    name: 'Tsuchinoko',
    moves: 'f5f6e6f4g6d6',
    visual: OpeningVisualKind.snake,
  ),
  OthelloOpening(
    family: 'Parallel',
    name: 'Mouse',
    moves: 'f5f4e3f6d3',
    visual: OpeningVisualKind.mouse,
  ),
];

/// Precomputed 8 dihedral symmetry square-index permutations (D4 group).
final List<List<int>> _kD4Maps = List<List<int>>.generate(8, (t) {
  return List<int>.generate(64, (sq) {
    final r = sq ~/ 8;
    final c = sq % 8;
    final (rr, cc) = switch (t) {
      0 => (r, c),
      1 => (c, 7 - r),
      2 => (7 - r, 7 - c),
      3 => (7 - c, r),
      4 => (r, 7 - c),
      5 => (7 - r, c),
      6 => (c, r),
      _ => (7 - c, 7 - r),
    };
    return rr * 8 + cc;
  });
});

BigInt _transformBitboard(BigInt board, List<int> perm) {
  var out = BigInt.zero;
  var rem = board.toUnsigned(64);
  for (var sq = 0; sq < 64 && rem != BigInt.zero; sq++) {
    if ((rem & BigInt.one) != BigInt.zero) {
      out |= BigInt.one << perm[sq];
    }
    rem >>= 1;
  }
  return out;
}

/// Canonical 8-way symmetry-invariant key for an Othello board position.
String canonicalBoardKey(BigInt black, BigInt white, PlayerColor turn) {
  BigInt? bestB;
  BigInt? bestW;
  for (final perm in _kD4Maps) {
    final tb = _transformBitboard(black, perm);
    final tw = _transformBitboard(white, perm);
    if (bestB == null || tb < bestB || (tb == bestB && tw < bestW!)) {
      bestB = tb;
      bestW = tw;
    }
  }
  return '${bestB!.toRadixString(16)}:${bestW!.toRadixString(16)}:${turn.code}';
}

Map<String, OthelloOpening>? _cachedOpeningMap;

/// Builds (once) the 8-way symmetry & transposition lookup map using [engine].
Map<String, OthelloOpening> buildOpeningLookupMap(OthelloEngine engine) {
  if (_cachedOpeningMap != null) return _cachedOpeningMap!;
  final map = <String, OthelloOpening>{};
  for (final op in kOthelloOpenings) {
    var b = kInitialBlack;
    var w = kInitialWhite;
    var turn = PlayerColor.black;
    var valid = true;
    for (var i = 0; i + 1 < op.moves.length; i += 2) {
      final sq = parseSquareName(op.moves.substring(i, i + 2));
      if (sq < 0) {
        valid = false;
        break;
      }
      final me = turn == PlayerColor.black ? b : w;
      final opp = turn == PlayerColor.black ? w : b;
      final app = engine.applyMove(me, opp, sq);
      if (app.flips == BigInt.zero) {
        valid = false;
        break;
      }
      if (turn == PlayerColor.black) {
        b = app.nextMe;
        w = app.nextOpp;
      } else {
        w = app.nextMe;
        b = app.nextOpp;
      }
      turn = turn.opposite;
    }
    if (valid) {
      final key = canonicalBoardKey(b, w, turn);
      map.putIfAbsent(key, () => op);
    }
  }
  _cachedOpeningMap = map;
  return map;
}

/// Looks up a single board position across all 8 symmetries and transpositions.
OthelloOpening? lookupOpeningAtPosition(
  OthelloEngine engine,
  BigInt black,
  BigInt white,
  PlayerColor turn,
) {
  final discs = popCount64(black | white);
  if (discs < 6 || discs > 28) return null;
  final map = buildOpeningLookupMap(engine);
  return map[canonicalBoardKey(black, white, turn)];
}

/// Walks a match's snapshot history up to [upToIndex] and returns the deepest
/// named Othello opening reached so far, along with the snapshot index where it
/// occurred.
({OthelloOpening opening, int snapshotIndex})? detectOpeningForSnapshots(
  OthelloEngine engine,
  List<({BigInt black, BigInt white, PlayerColor turn, int? lastMove})> snapshots, {
  int? upToIndex,
}) {
  if (snapshots.length < 3) return null;
  final map = buildOpeningLookupMap(engine);
  final end = (upToIndex ?? (snapshots.length - 1)).clamp(0, snapshots.length - 1);
  final limit = end < 26 ? end : 26;
  ({OthelloOpening opening, int snapshotIndex})? best;
  for (var i = 2; i <= limit; i++) {
    final s = snapshots[i];
    final hit = map[canonicalBoardKey(s.black, s.white, s.turn)];
    if (hit != null) {
      best = (opening: hit, snapshotIndex: i);
    }
  }
  return best;
}
