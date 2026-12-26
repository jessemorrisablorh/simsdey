import { ITelecomProvider } from './telecom.interface';
import {
  ESimProvisionResult,
  AvailableNumberDto,
  NumberType,
  NumberCapability,
  RentalBillingPeriod,
} from '../types/telecom';

export class EsimAccessProvider implements ITelecomProvider {
  readonly providerId = 'esim_access';
  readonly providerName = 'eSIM Access Global';
  private readonly accessCode: string;
  private readonly baseUrl: string;

  constructor(accessCode: string, baseUrl = 'https://api.esimaccess.com/api/v1') {
    this.accessCode = accessCode.trim();
    this.baseUrl = baseUrl;
  }

  /**
   * Provision a high-speed data eSIM via eSIM Access API.
   * If an access code is configured, issues an order to eSIM Access.
   * If running in test mode or without credentials, simulates realistic eSIM Access SM-DP+ LPA provisioning.
   */
  async provisionESim(
    userId: string,
    productId: string,
    countryCode: string,
    dataMb: number,
    days: number
  ): Promise<ESimProvisionResult> {
    const isValidateOnly = process.env.ESIM_ACCESS_VALIDATE_ONLY === 'true';

    // If live Access Code is configured in Secret Manager, execute real API call
    if (this.accessCode) {
      try {
        const packageCode = this.mapProductToPackageCode(productId, countryCode, dataMb, days);
        const transactionId = `tx_esa_${Date.now()}_${Math.floor(Math.random() * 1000)}`;

        const orderPayload = {
          transactionId,
          validateOnly: isValidateOnly,
          packageInfoList: [
            {
              packageCode,
              count: 1,
              price: Math.round(this.estimateWholesaleCost(dataMb) * 10000),
            },
          ],
        };

        const response = await fetch(`${this.baseUrl}/open/esim/order`, {
          method: 'POST',
          headers: {
            'RT-AccessCode': this.accessCode,
            'Content-Type': 'application/json',
          },
          body: JSON.stringify(orderPayload),
        });

        if (response.ok) {
          const result = (await response.json()) as any;
          if (result.success !== false && result.obj) {
            const orderNo = result.obj.orderNo || `ord_esa_${Date.now()}`;
            const esim = result.obj.esimList?.[0] || result.obj;

            const activationCode = esim.ac || esim.qrCodeUrl || '';
            const iccid = esim.iccid || '';
            if (!activationCode) {
              throw new Error(`eSIM Access order ${orderNo} did not include an activation code.`);
            }
            const smdpAddress = esim.smdpAddress || this.extractSmdpFromLpa(activationCode) || 'smdp.plus';

            const expires = new Date();
            expires.setDate(expires.getDate() + days);

            return {
              orderId: orderNo,
              iccid,
              smdpAddress,
              activationCode,
              qrCodeData: activationCode,
              provider: this.providerId,
              expiresAt: expires.toISOString(),
            };
          }
          throw new Error(result?.errorMsg || result?.message || 'eSIM Access provisioning failed.');
        } else {
          const errText = await response.text();
          throw new Error(`eSIM Access HTTP ${response.status}: ${errText}`);
        }
      } catch (err) {
        console.error('[eSIM Access] Exception contacting eSIM Access API:', err);
        throw err instanceof Error ? err : new Error('eSIM Access API request failed.');
      }
    }

    throw new Error('eSIM Access live credentials are not configured.');
  }

  /**
   * Check real-time bundle consumption & validity on eSIM Access
   */
  async getESIMStatus(iccid: string): Promise<any> {
    if (!this.accessCode) {
      throw new Error('eSIM Access live credentials are not configured.');
    }
    const response = await fetch(`${this.baseUrl}/open/esim/query`, {
      method: 'POST',
      headers: {
        'RT-AccessCode': this.accessCode,
        'Content-Type': 'application/json',
      },
      body: JSON.stringify({ iccid }),
    });
    if (!response.ok) {
      throw new Error(`eSIM Access status check failed (HTTP ${response.status}).`);
    }
    return await response.json();
  }

  /**
   * Check real-time eSIM Access partner wallet balance
   */
  async getBalance(): Promise<{ balance: number; currency: string }> {
    if (this.accessCode) {
      try {
        const response = await fetch(`${this.baseUrl}/open/balance/query`, {
          method: 'POST',
          headers: {
            'RT-AccessCode': this.accessCode,
            'Content-Type': 'application/json',
          },
          body: JSON.stringify({}),
        });

        if (response.ok) {
          const res = (await response.json()) as any;
          if (res.success && res.obj) {
            return {
              balance: res.obj.balance || 0,
              currency: 'USD',
            };
          }
        }
      } catch (err) {
        console.error('[eSIM Access] Failed to fetch balance:', err);
      }
    }

    return { balance: 0, currency: 'USD' };
  }

  private mapProductToPackageCode(productId: string, countryCode: string, dataMb: number, days: number): string {
    const gb = Math.max(1, Math.round(dataMb / 1024));
    return `PKG_${countryCode.toUpperCase()}_${gb}GB_${days}D`;
  }

  private estimateWholesaleCost(dataMb: number): number {
    const gb = Math.max(1, dataMb / 1024);
    return Math.round(gb * 1.8 * 100) / 100;
  }

  private extractSmdpFromLpa(lpa: string): string {
    const parts = lpa.split('$');
    return parts.length >= 2 ? parts[1] : 'smdp.plus';
  }

  // Virtual numbers and SMS are routed via Telnyx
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

