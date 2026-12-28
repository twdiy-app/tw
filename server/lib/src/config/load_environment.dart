import 'package:dotenv/dotenv.dart';
import 'package:server/src/config/fallback_getter.dart';

FallbackGetter loadEnvironment() {
  final env = DotEnv(includePlatformEnvironment: true, quiet: true)..load();
  return (key, {orElse}) => env.getOrElse(
    key,
    orElse ?? () => throw StateError('Missing required environment variable: $key'),
  );
}
