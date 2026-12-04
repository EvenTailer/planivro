import 'package:material_ui/material_ui.dart';

import 'app/planivro_app.dart';
import 'core/database/workspace_controller.dart';

void main(List<String> arguments) {
  WidgetsFlutterBinding.ensureInitialized();
  // Usability checks use a separate file and never change the owner's workspace.
  final reviewPath = arguments
      .where((argument) => argument.startsWith('--review-database='))
      .map((argument) => argument.substring('--review-database='.length))
      .firstOrNull;
  runApp(_PlanivroBootstrap(databasePath: reviewPath));
}

class _PlanivroBootstrap extends StatefulWidget {
  const _PlanivroBootstrap({this.databasePath});
  final String? databasePath;

  @override
  State<_PlanivroBootstrap> createState() => _PlanivroBootstrapState();
}

class _PlanivroBootstrapState extends State<_PlanivroBootstrap> {
  late Future<WorkspaceController> _workspace = WorkspaceController.open(
    databasePath: widget.databasePath,
  );

  @override
  Widget build(BuildContext context) => FutureBuilder<WorkspaceController>(
    future: _workspace,
    builder: (context, snapshot) {
      if (snapshot.hasData) {
        return PlanivroApp(controller: snapshot.requireData);
      }
      return MaterialApp(
        title: 'Planivro',
        debugShowCheckedModeBanner: false,
        home: Scaffold(
          body: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: snapshot.hasError
                    ? Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.folder_off_outlined, size: 40),
                          const SizedBox(height: 20),
                          const Text(
                            'Не удалось открыть данные Planivro',
                            textAlign: TextAlign.center,
                            style: TextStyle(fontSize: 22),
                          ),
                          const SizedBox(height: 12),
                          const Text(
                            'Проверьте свободное место и доступ к папке '
                            'приложения, затем повторите попытку.',
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 20),
                          FilledButton(
                            onPressed: () => setState(() {
                              _workspace = WorkspaceController.open(
                                databasePath: widget.databasePath,
                              );
                            }),
                            child: const Text('Повторить'),
                          ),
                        ],
                      )
                    : const Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          CircularProgressIndicator(),
                          SizedBox(height: 20),
                          Text('Открываем ваше пространство…'),
                        ],
                      ),
              ),
            ),
          ),
        ),
      );
    },
  );
}
