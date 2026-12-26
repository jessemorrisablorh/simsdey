import { ITelecomProvider } from './telecom.interface';
import { TelnyxProvider } from './telnyx.provider';
import { EsimGoProvider } from './esimgo.provider';
import { EsimAccessProvider } from './esimaccess.provider';
import { esimRouter } from './esim.router';

export class TelecomProviderFactory {
  static getProvider(
    providerName: string,
    overrides?: { apiKey?: string; apiSecret?: string }
  ): ITelecomProvider {
    const norm = (providerName || 'telnyx').toLowerCase().trim();

    if (norm === 'esim_access' || norm === 'esimaccess') {
      const accessCode = overrides?.apiKey || process.env.ESIM_ACCESS_CODE || '';
      return new EsimAccessProvider(accessCode);
    }

    if (norm === 'esim_go' || norm === 'esimgo') {
      const apiKey = overrides?.apiKey || process.env.ESIM_GO_API_KEY || '';
      return new EsimGoProvider(apiKey);
    }

    if (norm === 'multi_esim' || norm === 'router') {
      return esimRouter.getSupplier();
    }

    if (norm === 'telnyx') {
      const apiKey = overrides?.apiKey || process.env.TELNYX_API_KEY || '';
      return new TelnyxProvider(apiKey);
    }

    throw new Error(`Unsupported or unconfigured telecom provider: ${norm}`);
  }

  /**
   * Dynamically loads live provider credentials stored in Cloud Firestore (provider_configs),
   * allowing admins to configure Telnyx and eSIM provider keys directly from the Admin Portal.
   */
  static async getProviderWithFirestore(
    providerName: string,
    db?: any
  ): Promise<ITelecomProvider> {
    const norm = (providerName || 'telnyx').toLowerCase().trim();

    if (db) {
      try {
        const docId =
          (norm === 'esim_access' || norm === 'esimaccess') ? 'prov-esimaccess' :
          (norm === 'esim_go' || norm === 'esimgo') ? 'prov-esimgo' :
          `prov-${norm}`;

        const docSnap = await db.collection('provider_configs').doc(docId).get();
        if (docSnap.exists) {
          const data = docSnap.data();
          const apiKey = data?.apiKey || '';
          const apiSecret = data?.apiSecret || '';
          if (apiKey || apiSecret) {
            return this.getProvider(norm, { apiKey, apiSecret });
          }
        }
      } catch (err) {
        console.warn(`[ProviderFactory] Could not load credentials from Firestore for ${norm}:`, err);
      }
    }

    return this.getProvider(norm);
  }
}

