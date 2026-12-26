import { ITelecomProvider } from './telecom.interface';
import {
  ESimProvisionResult,
  AvailableNumberDto,
  NumberType,
  NumberCapability,
  RentalBillingPeriod,
} from '../types/telecom';

export interface EsimGoBundle {
  name: string;
  description: string;
  countries: string[];
  dataAmountMb: number;
  durationDays: number;
  priceWholesale: number;
}

export class EsimGoProvider implements ITelecomProvider {
  readonly providerId = 'esim_go';
  readonly providerName = 'eSIM Go Digital Connectivity';
  private readonly apiKey: string;
  private readonly baseUrl: string;

  constructor(apiKey: string, baseUrl = 'https://api.esim-go.com/v2.4') {
    this.apiKey = apiKey.trim();
    this.baseUrl = baseUrl;
  }

  /**
   * Provision a high-speed data eSIM via eSIM Go API.
   * If an API key is configured, issues an order to eSIM Go.
   * If running in test mode or without API key, simulates live eSIM Go SM-DP+ LPA provisioning.
   */
  async provisionESim(
    userId: string,
    productId: string,
    countryCode: string,
    dataMb: number,
    days: number
  ): Promise<ESimProvisionResult> {
    const isValidateOnly = process.env.ESIM_GO_VALIDATE_ONLY === 'true';

    // If live API key is available, call real eSIM Go API
    if (this.apiKey) {
      try {
        const bundleItem = this.mapProductToBundle(productId, countryCode, dataMb, days);
        const orderPayload = {
          type: isValidateOnly ? 'validate' : 'transaction',
          assign: true,
          Order: [
            {
              type: 'bundle',
              item: bundleItem,
              quantity: 1,
            },
          ],
        };

        const response = await fetch(`${this.baseUrl}/orders`, {
          method: 'POST',
          headers: {
            'X-API-Key': this.apiKey,
            'Content-Type': 'application/json',
          },
          body: JSON.stringify(orderPayload),
        });

        if (response.ok) {
          const result = (await response.json()) as any;
          const orderRef = result.orderReference || `ord_ego_${Date.now()}`;
          const esimData =
            result.order?.[0]?.esims?.[0] ||
            result.item?.esims?.[0] ||
            result.esims?.[0] ||
            result;

          const iccid = esimData.iccid || '';
          const smdpAddress = esimData.smdpAddress || 'smdp.io';
          const activationCode =
            esimData.qrCode ||
            (esimData.matchingId ? `LPA:1$${smdpAddress}$${esimData.matchingId}` : '');
          if (!activationCode) {
            throw new Error(`eSIM Go order ${orderRef} did not return an activation code.`);
          }

          const expires = new Date();
          expires.setDate(expires.getDate() + days);

          return {
            orderId: orderRef,
            iccid,
            smdpAddress,
            activationCode,
            qrCodeData: activationCode,
            provider: this.providerId,
            expiresAt: expires.toISOString(),
          };
        } else {
          const errText = await response.text();
          throw new Error(`eSIM Go HTTP ${response.status}: ${errText}`);
        }
      } catch (err) {
        console.error('[eSIM Go] Exception contacting eSIM Go API:', err);
        throw err instanceof Error ? err : new Error('eSIM Go API request failed.');
      }
    }

    throw new Error('eSIM Go live API key is not configured.');
  }

  /**
   * Check real-time bundle consumption & validity on eSIM Go
   */
  async getESIMStatus(iccid: string): Promise<any> {
    if (!this.apiKey) {
      throw new Error('eSIM Go live API key is not configured.');
    }
    const response = await fetch(`${this.baseUrl}/esims/${iccid}/bundles`, {
      method: 'GET',
      headers: {
        'X-API-Key': this.apiKey,
        'Content-Type': 'application/json',
      },
    });
    if (!response.ok) {
      throw new Error(`eSIM Go status check failed (HTTP ${response.status}).`);
    }
    return await response.json();
  }

  /**
   * Translates application product ID or parameters to eSIM Go bundle code
   */
  private mapProductToBundle(productId: string, countryCode: string, dataMb: number, days: number): string {
    const gb = Math.max(1, Math.round(dataMb / 1024));
    // Standard eSIM Go bundle pattern: esim_{DATA}GB_{DAYS}D_{COUNTRY}_R
    return `esim_${gb}GB_${days}D_${countryCode.toUpperCase()}_R`;
  }

  // Virtual numbers and SMS are routed via Telnyx; eSIM Go focuses solely on eSIM data
  async getAvailableNumbers(
    _countryCode: string,
    _type?: NumberType,
    _capability?: NumberCapability
  ): Promise<AvailableNumberDto[]> {
    return [];
  }

  async purchaseNumber(
    _userId: string,
    _phoneNumber: string,
    _billingPeriod: RentalBillingPeriod
  ): Promise<{ numberId: string; externalRef: string }> {
    throw new Error('Virtual number rentals are handled by Telnyx provider.');
  }

  async releaseNumber(_externalRef: string): Promise<boolean> {
    return false;
  }

  async sendSMS(
    _from: string,
    _to: string,
    _text: string
  ): Promise<{ messageId: string; status: string; cost: number }> {
    throw new Error('Outbound SMS messaging is handled by Telnyx provider.');
  }

  async initiateVoiceCall(
    _from: string,
    _to: string,
    _webrtcClientToken: string
  ): Promise<{ callControlId: string; status: string }> {
    throw new Error('Voice calling is handled by Telnyx provider.');
  }
}

