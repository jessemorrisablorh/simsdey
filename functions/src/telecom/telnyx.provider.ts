import { ITelecomProvider } from './telecom.interface';
import {
  ESimProvisionResult,
  AvailableNumberDto,
  NumberType,
  NumberCapability,
  RentalBillingPeriod,
} from '../types/telecom';

export class TelnyxProvider implements ITelecomProvider {
  readonly providerId = 'telnyx';
  readonly providerName = 'Telnyx Telecommunications Global';
  private readonly apiKey: string;

  constructor(apiKey: string) {
    this.apiKey = apiKey;
  }

  async getAvailableNumbers(
    countryCode: string,
    type?: NumberType,
    capability?: NumberCapability
  ): Promise<AvailableNumberDto[]> {
    if (!this.isConfigured) {
      throw new Error('Telnyx API key not configured.');
    }
    const cCode = (countryCode || 'US').toUpperCase();
    const res = await fetch(
      `https://api.telnyx.com/v2/available_phone_numbers?filter[country_code]=${encodeURIComponent(cCode)}&filter[limit]=12`,
      {
        headers: {
          Authorization: `Bearer ${this.apiKey.trim()}`,
          Accept: 'application/json',
        },
      }
    );
    if (!res.ok) {
      throw new Error(`Telnyx available numbers failed (HTTP ${res.status}).`);
    }
    const json = (await res.json()) as { data?: Array<any> };
    return (json.data || [])
      .filter((item) => item?.reservable !== false && !(item?.regulatory_requirements?.length > 0))
      .map((item) => {
        const monthly = Math.max(0.01, Number(item?.cost_information?.monthly_cost || 1.0));
        const upfront = Math.max(0, Number(item?.cost_information?.upfront_cost || 1.0));
        const firstMonthCost = Number((upfront + monthly).toFixed(2));
        const monthlyPrice = Number(Math.max(4.99, upfront + monthly * 2.2 + 1.50).toFixed(2));
        return {
          id: item.id || `tnx-${String(item.phone_number || '').replace(/\D/g, '')}`,
          phoneNumber: item.phone_number,
          countryCode: cCode,
          countryName: cCode === 'US' ? 'United States' : cCode,
          numberType: type || 'local',
          capability: capability || 'smsAndVoice',
          provider: 'telnyx',
          monthlyPrice,
          providerMonthlyCost: firstMonthCost,
          requiresIdentityVerification: false,
        };
      });
  }

  private get isConfigured(): boolean {
    const k = (this.apiKey || '').trim();
    return Boolean(k && !k.includes('placeholder') && !k.includes('test_api_key'));
  }

  private normalizePhoneE164(value: string): string {
    const cleaned = value.trim().replace(/[^\d+]/g, '');
    if (!cleaned) return '';
    return cleaned.startsWith('+') ? cleaned : `+${cleaned}`;
  }

  private isLikelyPhoneNumber(value: string): boolean {
    const trimmed = (value || '').trim();
    return trimmed.startsWith('+') || /^\+?[\d\s()-]{7,20}$/.test(trimmed);
  }

  private async lookupPhoneNumberIds(phoneNumber: string): Promise<{ foundAny: boolean; ids: string[] }> {
    const e164 = this.normalizePhoneE164(phoneNumber);
    if (!e164 || !this.isConfigured) {
      return { foundAny: false, ids: [] };
    }

    const url = `https://api.telnyx.com/v2/phone_numbers?filter[phone_number]=${encodeURIComponent(e164)}`;
    const response = await fetch(url, {
      method: 'GET',
      headers: {
        Authorization: `Bearer ${this.apiKey.trim()}`,
        Accept: 'application/json',
      },
    });

    if (!response.ok) {
      const errText = await response.text();
      console.error(`[Telnyx] Lookup failed (${response.status}): ${errText}`);
      throw new Error(`Telnyx phone lookup failed (${response.status})`);
    }

    const payload = (await response.json()) as { data?: Array<{ id?: string }> };
    const ids = (payload.data || [])
      .map((item) => item.id?.trim() || '')
      .filter(Boolean);

    return { foundAny: ids.length > 0, ids };
  }

  async purchaseNumber(
    userId: string,
    phoneNumber: string,
    billingPeriod: RentalBillingPeriod
  ): Promise<{ numberId: string; externalRef: string }> {
    if (!this.isConfigured) {
      throw new Error('Telnyx live API key is not configured.');
    }

    const response = await fetch('https://api.telnyx.com/v2/number_orders', {
      method: 'POST',
      headers: {
        Authorization: `Bearer ${this.apiKey.trim()}`,
        'Content-Type': 'application/json',
        Accept: 'application/json',
      },
      body: JSON.stringify({
        phone_numbers: [{ phone_number: phoneNumber }],
        messaging_profile_id: '4001a201-265b-4f1a-a710-801be0852bd9',
        connection_id: '3098500431794406958',
      }),
    });

    if (!response.ok) {
      const errText = await response.text();
      console.error(`[Telnyx] Number order failed (${response.status}): ${errText}`);
      throw new Error(`Telnyx carrier purchase rejected: ${errText}`);
    }

    const json = (await response.json()) as {
      data?: {
        id?: string;
        phone_numbers?: Array<{ id?: string; phone_number?: string }>;
      };
    };

    const orderId = json.data?.id || `telnyx_order_${Date.now()}`;
    const orderedNum = json.data?.phone_numbers?.[0];
    const externalRef = orderedNum?.id || orderedNum?.phone_number || phoneNumber;

    return {
      numberId: orderId,
      externalRef,
    };
  }

  async releaseNumber(externalRef: string): Promise<boolean> {
    const ref = (externalRef || '').trim();
    if (!ref) return false;
    if (!this.isConfigured) {
      console.warn('[Telnyx] releaseNumber skipped: API key not configured.');
      return false;
    }

    try {
      // If given an E.164 phone number (or non-Telnyx-ID), resolve the Telnyx phone_number UUID first.
      if (this.isLikelyPhoneNumber(ref) || ref.startsWith('tnx-') || ref.startsWith('telnyx_')) {
        if (!this.isLikelyPhoneNumber(ref)) {
          return false;
        }
        const { foundAny, ids } = await this.lookupPhoneNumberIds(ref);
        if (!foundAny) {
          // Number is no longer present on the Telnyx account (already released).
          return true;
        }
        let allReleased = true;
        for (const id of ids) {
          const delRes = await fetch(`https://api.telnyx.com/v2/phone_numbers/${encodeURIComponent(id)}`, {
            method: 'DELETE',
            headers: {
              Authorization: `Bearer ${this.apiKey.trim()}`,
              Accept: 'application/json',
            },
          });
          if (!delRes.ok && delRes.status !== 404) {
            const errText = await delRes.text();
            console.error(`[Telnyx] Failed to delete number ${id} (${delRes.status}): ${errText}`);
            allReleased = false;
          }
        }
        return allReleased;
      }

      // Direct Telnyx phone_number resource UUID
      const response = await fetch(`https://api.telnyx.com/v2/phone_numbers/${encodeURIComponent(ref)}`, {
        method: 'DELETE',
        headers: {
          Authorization: `Bearer ${this.apiKey.trim()}`,
          Accept: 'application/json',
        },
      });

      if (response.ok || response.status === 404) {
        return true;
      }

      const errText = await response.text();
      console.error(`[Telnyx] Delete number ${ref} failed (${response.status}): ${errText}`);
      return false;
    } catch (err) {
      console.error('[Telnyx] Error releasing number:', err);
      return false;
    }
  }

  async provisionESim(
    _userId: string,
    _productId: string,
    _countryCode: string,
    _dataMb: number,
    _days: number
  ): Promise<ESimProvisionResult> {
    throw new Error('eSIM provisioning is handled by eSIM Access / eSIM Go providers.');
  }

  async sendSMS(
    from: string,
    to: string,
    text: string
  ): Promise<{ messageId: string; status: string; cost: number }> {
    if (!this.isConfigured) {
      throw new Error('Telnyx live API key is not configured.');
    }
    const response = await fetch('https://api.telnyx.com/v2/messages', {
      method: 'POST',
      headers: {
        Authorization: `Bearer ${this.apiKey.trim()}`,
        'Content-Type': 'application/json',
      },
      body: JSON.stringify({ from, to, text }),
    });
    if (!response.ok) {
      const errText = await response.text();
      throw new Error(`Telnyx outbound SMS rejected (${response.status}): ${errText}`);
    }
    const json = (await response.json()) as { data?: { id?: string } };
    return {
      messageId: json.data?.id || `telnyx_msg_${Date.now()}`,
      status: 'queued',
      cost: 0.02,
    };
  }

  async initiateVoiceCall(
    _from: string,
    _to: string,
    _webrtcClientToken: string
  ): Promise<{ callControlId: string; status: string }> {
    throw new Error('Voice calling is coming soon once outbound carrier voice bridging is activated.');
  }
}
