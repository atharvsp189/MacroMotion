const String kExerciseGifBaseUrl =
    'https://raw.githubusercontent.com/hasaneyldrm/exercises-dataset/main/';

class SeedExercise {
  const SeedExercise(
    this.name,
    this.muscleGroup,
    this.equipment,
    this.aliases, {
    this.exerciseType = 'strength',
    this.gifPath,
  });

  final String name;
  final String muscleGroup;
  final String equipment;
  final List<String> aliases;
  final String exerciseType; // 'strength' | 'cardio' | 'bodyweight' | 'mobility'
  final String? gifPath;

  String? get formMediaUrl =>
      gifPath == null ? null : '$kExerciseGifBaseUrl$gifPath';
}

/// Canonical built-in exercise catalog.
/// Form GIFs use a consistent white-background animation set from
/// hasaneyldrm/exercises-dataset (media © Gym visual — https://gymvisual.com/).
const List<SeedExercise> kSeedExercises = [
  // Chest
  SeedExercise(
    'Barbell Bench Press',
    'Chest',
    'Barbell',
    ['bench press', 'bench', 'flat bench', 'flat barbell bench', 'bb bench'],
    gifPath: 'videos/0025-EIeI8Vf.gif',
  ),
  SeedExercise(
    'Incline Barbell Bench Press',
    'Chest',
    'Barbell',
    ['incline bench', 'incline bench press', 'incline barbell press'],
    gifPath: 'videos/0047-3TZduzM.gif',
  ),
  SeedExercise(
    'Dumbbell Bench Press',
    'Chest',
    'Dumbbell',
    ['db bench', 'db bench press', 'flat dumbbell press'],
    gifPath: 'videos/0289-SpYC0Kp.gif',
  ),
  SeedExercise(
    'Incline Dumbbell Press',
    'Chest',
    'Dumbbell',
    ['incline db press', 'incline dumbbell bench', 'incline dumbell press'],
    gifPath: 'videos/0314-ns0SIbU.gif',
  ),
  SeedExercise(
    'Cable Chest Fly',
    'Chest',
    'Cable',
    ['cable fly', 'cable crossover', 'chest fly', 'pec deck'],
    gifPath: 'videos/0227-Pr9Rhf4.gif',
  ),
  SeedExercise(
    'Push-Up',
    'Chest',
    'Bodyweight',
    ['push up', 'pushups', 'push ups'],
    exerciseType: 'bodyweight',
    gifPath: 'videos/0662-I4hDWkc.gif',
  ),
  SeedExercise(
    'Dip',
    'Chest',
    'Bodyweight',
    ['dips', 'chest dip', 'parallel bar dip'],
    exerciseType: 'bodyweight',
    gifPath: 'videos/0251-9WTm7dq.gif',
  ),

  // Back
  SeedExercise(
    'Deadlift',
    'Back',
    'Barbell',
    ['conventional deadlift', 'bb deadlift', 'barbell deadlift'],
    gifPath: 'videos/0032-ila4NZS.gif',
  ),
  SeedExercise(
    'Pull-Up',
    'Back',
    'Bodyweight',
    ['pull up', 'pullups', 'pull ups', 'chin up'],
    exerciseType: 'bodyweight',
    gifPath: 'videos/0652-lBDjFxJ.gif',
  ),
  SeedExercise(
    'Lat Pulldown',
    'Back',
    'Cable',
    ['lat pull down', 'pulldown', 'wide grip pulldown'],
    gifPath: 'videos/0198-RVwzP10.gif',
  ),
  SeedExercise(
    'Barbell Row',
    'Back',
    'Barbell',
    ['bent over row', 'bb row', 'pendlay row'],
    gifPath: 'videos/0027-eZyBC3j.gif',
  ),
  SeedExercise(
    'Dumbbell Row',
    'Back',
    'Dumbbell',
    ['one arm row', 'single arm db row', 'db row'],
    gifPath: 'videos/0293-BJ0Hz5L.gif',
  ),
  SeedExercise(
    'Seated Cable Row',
    'Back',
    'Cable',
    ['cable row', 'seated row', 'low row'],
    gifPath: 'videos/0861-fUBheHs.gif',
  ),
  SeedExercise(
    'Face Pull',
    'Back',
    'Cable',
    ['face pulls', 'cable face pull'],
    gifPath: 'videos/0233-ZfyAGhK.gif',
  ),

  // Shoulders
  SeedExercise(
    'Overhead Press',
    'Shoulders',
    'Barbell',
    ['ohp', 'military press', 'shoulder press', 'barbell shoulder press'],
    gifPath: 'videos/0091-kTbSH9h.gif',
  ),
  SeedExercise(
    'Dumbbell Shoulder Press',
    'Shoulders',
    'Dumbbell',
    ['db shoulder press', 'seated db press', 'arnold press'],
    gifPath: 'videos/0405-znQUdHY.gif',
  ),
  SeedExercise(
    'Lateral Raise',
    'Shoulders',
    'Dumbbell',
    ['side raise', 'side lateral raise', 'db lateral raise', 'lateral raises'],
    gifPath: 'videos/0334-DsgkuIt.gif',
  ),
  SeedExercise(
    'Rear Delt Fly',
    'Shoulders',
    'Dumbbell',
    ['reverse fly', 'rear delt raise', 'reverse pec deck'],
    gifPath: 'videos/0378-8DiFDVA.gif',
  ),
  SeedExercise(
    'Barbell Shrug',
    'Shoulders',
    'Barbell',
    ['shrugs', 'dumbbell shrug', 'traps shrug'],
    gifPath: 'videos/0095-dG7tG5y.gif',
  ),

  // Legs
  SeedExercise(
    'Barbell Back Squat',
    'Legs',
    'Barbell',
    ['squat', 'squats', 'back squat', 'bb squat'],
    gifPath: 'videos/0043-qXTaZnJ.gif',
  ),
  SeedExercise(
    'Front Squat',
    'Legs',
    'Barbell',
    ['barbell front squat'],
    gifPath: 'videos/0042-zG0zs85.gif',
  ),
  SeedExercise(
    'Leg Press',
    'Legs',
    'Machine',
    ['45 degree leg press'],
    gifPath: 'videos/1463-2Qh2J1e.gif',
  ),
  SeedExercise(
    'Romanian Deadlift',
    'Legs',
    'Barbell',
    ['rdl', 'stiff leg deadlift', 'db rdl'],
    gifPath: 'videos/0085-wQ2c4XD.gif',
  ),
  SeedExercise(
    'Walking Lunge',
    'Legs',
    'Dumbbell',
    ['lunges', 'lunge', 'dumbbell lunge', 'reverse lunge'],
    gifPath: 'videos/0336-RRWFUcw.gif',
  ),
  SeedExercise(
    'Bulgarian Split Squat',
    'Legs',
    'Dumbbell',
    ['split squat', 'bss'],
    gifPath: 'videos/0410-qx4fgX7.gif',
  ),
  SeedExercise(
    'Leg Extension',
    'Legs',
    'Machine',
    ['quad extension', 'leg extensions'],
    gifPath: 'videos/0585-my33uHU.gif',
  ),
  SeedExercise(
    'Leg Curl',
    'Legs',
    'Machine',
    ['hamstring curl', 'lying leg curl', 'seated leg curl'],
    gifPath: 'videos/0586-17lJ1kr.gif',
  ),
  SeedExercise(
    'Standing Calf Raise',
    'Legs',
    'Machine',
    ['calf raise', 'calf raises', 'seated calf raise'],
    gifPath: 'videos/0605-ykUOVze.gif',
  ),
  SeedExercise(
    'Hip Thrust',
    'Legs',
    'Barbell',
    ['barbell hip thrust', 'glute bridge'],
    gifPath: 'videos/1409-qKBpF7I.gif',
  ),

  // Arms
  SeedExercise(
    'Barbell Curl',
    'Arms',
    'Barbell',
    ['bicep curl', 'ez bar curl', 'barbell bicep curl'],
    gifPath: 'videos/0031-25GPyDY.gif',
  ),
  SeedExercise(
    'Dumbbell Curl',
    'Arms',
    'Dumbbell',
    ['db curl', 'bicep curls', 'alternating curl'],
    gifPath: 'videos/0294-NbVPDMW.gif',
  ),
  SeedExercise(
    'Hammer Curl',
    'Arms',
    'Dumbbell',
    ['hammer curls', 'db hammer curl'],
    gifPath: 'videos/0313-slDvUAU.gif',
  ),
  SeedExercise(
    'Cable Tricep Pushdown',
    'Arms',
    'Cable',
    ['tricep pushdown', 'rope pushdown', 'triceps pushdown'],
    gifPath: 'videos/0201-3ZflifB.gif',
  ),
  SeedExercise(
    'Overhead Tricep Extension',
    'Arms',
    'Cable',
    ['tricep extension', 'skull crusher', 'skullcrushers', 'overhead extension'],
    gifPath: 'videos/0430-PdmaD0N.gif',
  ),
  SeedExercise(
    'Preacher Curl',
    'Arms',
    'Machine',
    ['machine curl'],
    gifPath: 'videos/0070-qOgPVf6.gif',
  ),

  // Core
  SeedExercise(
    'Plank',
    'Core',
    'Bodyweight',
    ['front plank'],
    exerciseType: 'bodyweight',
    gifPath: 'videos/2135-VBAWRPG.gif',
  ),
  SeedExercise(
    'Hanging Leg Raise',
    'Core',
    'Bodyweight',
    ['leg raise', 'leg raises', 'hanging knee raise'],
    exerciseType: 'bodyweight',
    gifPath: 'videos/0472-I3tsCnC.gif',
  ),
  SeedExercise(
    'Forward Crunches',
    'Core',
    'Bodyweight',
    ['crunch', 'crunches', 'ab crunch', 'forward crunch', 'abdominal crunch'],
    exerciseType: 'bodyweight',
    gifPath: 'videos/0274-TFqbd8t.gif',
  ),
  SeedExercise(
    'Reverse Crunches',
    'Core',
    'Bodyweight',
    ['reverse crunch', 'lower ab crunch'],
    exerciseType: 'bodyweight',
    gifPath: 'videos/0872-nCU1Ekp.gif',
  ),
  SeedExercise(
    'Cable Crunch',
    'Core',
    'Cable',
    ['cable crunches', 'kneeling cable crunch'],
    gifPath: 'videos/0175-WW95auq.gif',
  ),
  SeedExercise(
    'Farmer Carry',
    'Core',
    'Dumbbell',
    ['farmers walk', 'farmer walk'],
    gifPath: 'videos/2133-qPEzJjA.gif',
  ),

  // Cardio
  SeedExercise(
    'Treadmill',
    'Cardio',
    'Machine',
    ['treadmill run', 'running', 'jogging', 'run', 'incline walk'],
    exerciseType: 'cardio',
    gifPath: 'videos/0684-y5p0H8a.gif',
  ),
  SeedExercise(
    'Cycling',
    'Cardio',
    'Machine',
    ['stationary bike', 'bike', 'spin', 'indoor cycling'],
    exerciseType: 'cardio',
    gifPath: 'videos/2138-H1PESYI.gif',
  ),
  SeedExercise(
    'Rowing Machine',
    'Cardio',
    'Machine',
    ['rowing', 'row', 'erg row', 'concept2 row', 'rower'],
    exerciseType: 'cardio',
    // No exact erg rower GIF in dataset; users can attach a local GIF or URL.
  ),
  SeedExercise(
    'Ski Erg',
    'Cardio',
    'Machine',
    ['ski', 'skierg', 'ski machine', 'ski ergometer'],
    exerciseType: 'cardio',
    gifPath: 'videos/2142-vpQaQkH.gif',
  ),
  SeedExercise(
    'Elliptical',
    'Cardio',
    'Machine',
    ['cross trainer', 'elliptical trainer'],
    exerciseType: 'cardio',
    gifPath: 'videos/2141-rjtuP6X.gif',
  ),
  SeedExercise(
    'Stair Climber',
    'Cardio',
    'Machine',
    ['stairmaster', 'stairs', 'stepmill'],
    exerciseType: 'cardio',
    gifPath: 'videos/2311-j9Q5crt.gif',
  ),
  SeedExercise(
    'Jump Rope',
    'Cardio',
    'Bodyweight',
    ['skipping', 'skipping rope'],
    exerciseType: 'cardio',
    gifPath: 'videos/2612-e1e76I2.gif',
  ),
  SeedExercise(
    'Battle Ropes',
    'Cardio',
    'Other',
    ['battle rope', 'ropes'],
    exerciseType: 'cardio',
    gifPath: 'videos/0128-RJa4tCo.gif',
  ),

  // Warm-up & Mobility
  SeedExercise(
    'Warm-Up',
    'Mobility',
    'Bodyweight',
    ['warm up', 'warmup', 'dynamic warmup', 'dynamic warm up'],
    exerciseType: 'mobility',
    gifPath: 'videos/3224-1g5bPpA.gif',
  ),
  SeedExercise(
    'Stretching',
    'Mobility',
    'Bodyweight',
    ['stretch', 'cool down', 'cooldown', 'static stretching', 'mobility'],
    exerciseType: 'mobility',
    gifPath: 'videos/1511-99rWm7w.gif',
  ),
  SeedExercise(
    'Foam Rolling',
    'Mobility',
    'Other',
    ['foam roll', 'myofascial release'],
    exerciseType: 'mobility',
    gifPath: 'videos/2208-isofgzg.gif',
  ),
];
