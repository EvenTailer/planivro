import 'package:flutter/foundation.dart';

const productionApiUrl = 'https://api.gramilya.xyz/v1';

// Enable only for deployments with verified email delivery.
const accountMailActionsEnabled = bool.fromEnvironment(
  'PLANIVRO_ACCOUNT_MAIL_ACTIONS',
);
const accountPasswordRecoveryEnabled = bool.fromEnvironment(
  'PLANIVRO_PASSWORD_RECOVERY_ENABLED',
);

// Developer overrides can never enable anonymous access in a release build.
const developerToolsEnabled =
    kDebugMode && bool.fromEnvironment('PLANIVRO_DEVELOPER_TOOLS');
const localReviewEnabled =
    developerToolsEnabled && bool.fromEnvironment('PLANIVRO_LOCAL_REVIEW');
const clientApiUrl = developerToolsEnabled
    ? String.fromEnvironment('PLANIVRO_API_URL', defaultValue: productionApiUrl)
    : productionApiUrl;
