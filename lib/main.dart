import 'package:material_ui/material_ui.dart';

/// Short commit id baked in by the deploy workflow, so a glance at the screen
/// shows which build is running. Local builds show "dev".
const String buildStamp = String.fromEnvironment(
  'BUILD_SHA',
  defaultValue: 'dev',
);

void main() {
  runApp(const LuminorApp());
}

class LuminorApp extends StatelessWidget {
  const LuminorApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Luminor',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFFFFC857),
          brightness: Brightness.dark,
        ),
      ),
      home: const PlaceholderScreen(),
    );
  }
}

/// Fills whatever space the window gives it and scales its content to fit,
/// so nothing ever needs to scroll.
class PlaceholderScreen extends StatelessWidget {
  const PlaceholderScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final size = constraints.biggest;
            return Center(
              child: FractionallySizedBox(
                widthFactor: 0.8,
                heightFactor: 0.5,
                child: FittedBox(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('Luminor', style: textTheme.displayLarge),
                      Text(
                        '${size.width.round()} x ${size.height.round()}'
                        '  ·  build $buildStamp',
                        style: textTheme.titleMedium,
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
