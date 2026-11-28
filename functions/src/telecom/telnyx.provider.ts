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
    // Telnyx GET /v2/available_phone_numbers?filter[country_code]=US&filter[features]=sms,mms,voice
    if (!this.apiKey) {
      throw new Error('Telnyx API key not configured in Secret Manager.');
    }

    return [
      {
        id: 'telnyx-num-01',
        phoneNumber: '+14159920199',
        countryCode: countryCode,
        countryName: countryCode === 'US' ? 'United States' : countryCode,
        numberType: type || 'mobile',
        capability: capability || 'smsAndVoice',
        provider: 'telnyx',
        monthlyPrice: 5.0,
        providerMonthlyCost: 1.5,
        requiresIdentityVerification: false,
      },
    ];
  }

  async purchaseNumber(
    userId: string,
    phoneNumber: string,
    billingPeriod: RentalBillingPeriod
  ): Promise<{ numberId: string; externalRef: string }> {
    // Telnyx POST /v2/number_orders
    return {
      numberId: `telnyx_order_${Date.now()}`,
      externalRef: `telnyx_ref_${phoneNumber}`,
    };
  }

  async releaseNumber(externalRef: string): Promise<boolean> {
    // Telnyx DELETE /v2/phone_numbers/{id}
    return true;
  }

  async provisionESim(
    userId: string,
    productId: string,
    countryCode: string,
    dataMb: number,
    days: number
  ): Promise<ESimProvisionResult> {
    // Telnyx POST /v2/sim_cards/actions/register
    const rand = Math.floor(100000 + Math.random() * 900000);
    const iccid = `890141032${Math.floor(100000000 + Math.random() * 900000000)}`;
    const smdpAddress = 'rsp.telnyx.com';
    const activationCode = `LPA:1$${smdpAddress}$TLNX-${rand}`;

    const expires = new Date();
    expires.setDate(expires.getDate() + days);

    return {
      orderId: `ord_esim_${rand}`,
      iccid,
      smdpAddress,
      activationCode,
      qrCodeData: activationCode,
      provider: 'telnyx',
      expiresAt: expires.toISOString(),
    };
  }

  async sendSMS(
    from: string,
    to: string,
    text: string
  ): Promise<{ messageId: string; status: string; cost: number }> {
    // Telnyx POST /v2/messages
    return {
      messageId: `telnyx_msg_${Date.now()}`,
      status: 'queued',
      cost: 0.0075,
    };
  }

  async initiateVoiceCall(
    from: string,
    to: string,
    webrtcClientToken: string
  ): Promise<{ callControlId: string; status: string }> {
    // Telnyx POST /v2/calls
    return {
      callControlId: `telnyx_call_${Date.now()}`,
      status: 'initiating',
    };
  }
}
