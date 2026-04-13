import '../services/remote_config_service.dart';

class ApiConfig {
  static String get baseUrl => RemoteConfigService.cloudFunctionBaseUrl;
  static String get sosEndpoint => '$baseUrl/sos';
  static String get subscribeUserEndpoint => '$baseUrl/subscribe-user';
  static String get markSeenEndpoint => '$baseUrl/sos/mark-seen';
  static String get deleteUserDataEndpoint => '$baseUrl/delete-user-data';
  static String get chatInitiateEndpoint => '$baseUrl/chat/initiate';
  static String get chatSendMessageEndpoint => '$baseUrl/chat/send-message';
  static String get uploadPhotoEndpoint => '$baseUrl/sos/upload-photo';
  static String get uploadVoiceEndpoint => '$baseUrl/sos/upload-voice';
}
