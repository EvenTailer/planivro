import 'package:flutter/foundation.dart';

const productionApiUrl = 'https://api.gramilya.xyz/v1';

// Developer overrides can never enable anonymous access in a release build.
const developerToolsEnabled =
    kDebugMode && bool.fromEnvironment('PLANIVRO_DEVELOPER_TOOLS');
const localReviewEnabled =
    developerToolsEnabled && bool.fromEnvironment('PLANIVRO_LOCAL_REVIEW');
const clientApiUrl = developerToolsEnabled
    ? String.fromEnvironment('PLANIVRO_API_URL', defaultValue: productionApiUrl)
    : productionApiUrl;
