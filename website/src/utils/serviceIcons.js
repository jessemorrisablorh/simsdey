/**
 * Service App Icon resolver matching Flutter lib/shared/widgets/service_app_icon.dart
 */
export function getServiceIconPath(serviceId = '') {
  const cleanId = (serviceId || '').trim().toLowerCase();
  if (cleanId.includes('whatsapp')) return '/icons/services/whatsapp.png';
  if (cleanId.includes('telegram')) return '/icons/services/telegram.png';
  if (cleanId.includes('openai') || cleanId.includes('chatgpt')) return '/icons/services/openai.png';
  if (cleanId.includes('google') || cleanId.includes('gmail') || cleanId.includes('youtube')) return '/icons/services/google.png';
  if (cleanId.includes('instagram')) return '/icons/services/instagram.png';
  if (cleanId.includes('twitter') || cleanId === 'x' || cleanId.includes('x (')) return '/icons/services/twitter.png';
  if (cleanId.includes('tiktok')) return '/icons/services/tiktok.png';
  if (cleanId.includes('discord')) return '/icons/services/discord.png';
  if (cleanId.includes('apple') || cleanId.includes('icloud')) return '/icons/services/apple.png';
  if (cleanId.includes('netflix')) return '/icons/services/netflix.png';
  if (cleanId.includes('uber')) return '/icons/services/uber.png';
  if (cleanId.includes('tinder')) return '/icons/services/tinder.png';
  if (cleanId.includes('steam')) return '/icons/services/steam.png';
  if (cleanId.includes('microsoft') || cleanId.includes('outlook') || cleanId.includes('hotmail')) return '/icons/services/microsoft.png';
  if (cleanId.includes('paypal')) return '/icons/services/paypal.png';
  if (cleanId.includes('amazon')) return '/icons/services/amazon.png';
  if (cleanId.includes('facebook') || cleanId.includes('meta')) return '/icons/services/facebook.png';
  if (cleanId.includes('snapchat')) return '/icons/services/snapchat.png';
  if (cleanId.includes('linkedin')) return '/icons/services/linkedin.png';
  if (cleanId.includes('spotify')) return '/icons/services/spotify.png';
  if (cleanId.includes('reddit')) return '/icons/services/reddit.png';
  return '/icons/services/any_other.png';
}
