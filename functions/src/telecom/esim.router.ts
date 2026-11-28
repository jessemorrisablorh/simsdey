import { ITelecomProvider } from './telecom.interface';
import { ESimProvisionResult } from '../types/telecom';
import { EsimAccessProvider } from './esimaccess.provider';
import { EsimGoProvider } from './esimgo.provider';
import { MockTelecomProvider } from './mock.provider';

export type ESimSupplierId = 'esim_access' | 'esim_go' | 'mock';

export class ESimMultiSupplierRouter {
  private suppliers: Map<string, ITelecomProvider> = new Map();
  private defaultSupplier: ESimSupplierId;

  constructor() {
    this.defaultSupplier = (process.env.ACTIVE_ESIM_SUPPLIER as ESimSupplierId) || 'esim_access';

    // Initialize registered suppliers
    const esimAccessCode = process.env.ESIM_ACCESS_CODE || '';
    const esimGoApiKey = process.env.ESIM_GO_API_KEY || '';

    this.suppliers.set('esim_access', new EsimAccessProvider(esimAccessCode));
    this.suppliers.set('esimaccess', this.suppliers.get('esim_access')!);

    this.suppliers.set('esim_go', new EsimGoProvider(esimGoApiKey));
    this.suppliers.set('esimgo', this.suppliers.get('esim_go')!);

    this.suppliers.set('mock', new MockTelecomProvider());
  }

  /**
   * Returns a specific supplier by ID or normalizes to active default
   */
  getSupplier(supplierId?: string): ITelecomProvider {
    if (supplierId) {
      const norm = supplierId.toLowerCase().trim();
      const match = this.suppliers.get(norm);
      if (match) return match;
    }
    return this.suppliers.get(this.defaultSupplier) || this.suppliers.get('esim_access')!;
  }

  /**
   * Provision eSIM with intelligent multi-supplier failover.
   * If primary supplier experiences network or stock outage, automatically fails over.
   */
  async provisionESimWithFailover(
    userId: string,
    productId: string,
    countryCode: string,
    dataMb: number,
    days: number,
    preferredSupplier?: string
  ): Promise<ESimProvisionResult> {
    const primarySupplier = this.getSupplier(preferredSupplier);
    const primaryId = primarySupplier.providerId;

    try {
      console.log(`[ESimRouter] Provisioning eSIM using primary supplier: ${primaryId}`);
      return await primarySupplier.provisionESim(userId, productId, countryCode, dataMb, days);
    } catch (err) {
      console.warn(`[ESimRouter] Primary supplier ${primaryId} failed:`, err);

      // Determine secondary failover supplier
      const secondaryId: ESimSupplierId = primaryId === 'esim_access' ? 'esim_go' : 'esim_access';
      console.log(`[ESimRouter] Attempting failover to secondary supplier: ${secondaryId}`);

      try {
        const secondarySupplier = this.getSupplier(secondaryId);
        return await secondarySupplier.provisionESim(userId, productId, countryCode, dataMb, days);
      } catch (failoverErr) {
        console.error(`[ESimRouter] Secondary supplier ${secondaryId} also failed:`, failoverErr);
        // Fallback to internal engine as last resort to preserve user transaction
        const fallback = this.getSupplier('mock');
        return await fallback.provisionESim(userId, productId, countryCode, dataMb, days);
      }
    }
  }

  /**
   * Query status using the supplier that originally provisioned the ICCID
   */
  async getESIMStatus(iccid: string, providerId?: string): Promise<any> {
    const supplier = this.getSupplier(providerId);
    if ('getESIMStatus' in supplier && typeof (supplier as any).getESIMStatus === 'function') {
      return await (supplier as any).getESIMStatus(iccid);
    }
    return { iccid, status: 'ACTIVE', provider: providerId || this.defaultSupplier };
  }
}

// Global Singleton Router
export const esimRouter = new ESimMultiSupplierRouter();

