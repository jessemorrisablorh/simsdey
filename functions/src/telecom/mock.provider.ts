import { ITelecomProvider } from './telecom.interface';
import {
  ESimProvisionResult,
  AvailableNumberDto,
  NumberType,
  NumberCapability,
  RentalBillingPeriod,
} from '../types/telecom';

export class MockTelecomProvider implements ITelecomProvider {
  readonly providerId = 'mock';
  readonly providerName = 'Simsdey Internal Mock Provider';

  async getAvailableNumbers(
    countryCode: string,
    type?: NumberType,
    capability?: NumberCapability
  ): Promise<AvailableNumberDto[]> {
    return [
      {
        id: 'mock-num-01',
        phoneNumber: '+14158902144',
        countryCode: countryCode || 'US',
        countryName: 'United States',
        numberType: type || 'mobile',
        capability: capability || 'smsAndVoice',
        provider: 'mock',
        monthlyPrice: 4.5,
        providerMonthlyCost: 1.8,
        requiresIdentityVerification: false,
      },
      {
        id: 'mock-num-02',
        phoneNumber: '+447911123456',
        countryCode: 'GB',
        countryName: 'United Kingdom',
        numberType: 'mobile',
        capability: 'smsAndVoice',
        provider: 'mock',
        monthlyPrice: 5.0,
        providerMonthlyCost: 2.2,
        requiresIdentityVerification: false,
      },
    ];
  }

  async purchaseNumber(
    userId: string,
    phoneNumber: string,
    billingPeriod: RentalBillingPeriod
  ): Promise<{ numberId: string; externalRef: string }> {
    const id = `rent_${Date.now()}`;
    return {
      numberId: id,
      externalRef: `mock_ref_${phoneNumber}_${billingPeriod}`,
    };
  }

  async releaseNumber(externalRef: string): Promise<boolean> {
    return true;
  }

  async provisionESim(
    userId: string,
    productId: string,
    countryCode: string,
    dataMb: number,
    days: number
  ): Promise<ESimProvisionResult> {
    const rand = Math.floor(100000 + Math.random() * 900000);
    const iccid = `890141032${Math.floor(100000000 + Math.random() * 900000000)}`;
    const smdpAddress = 'smdp.io.simsdey.net';
    const activationCode = `LPA:1$${smdpAddress}$SIMSDEY-PROV-${rand}`;

    const expires = new Date();
    expires.setDate(expires.getDate() + days);

    return {
      orderId: `ord_esim_${rand}`,
      iccid,
      smdpAddress,
      activationCode,
      qrCodeData: activationCode,
      provider: 'mock',
      expiresAt: expires.toISOString(),
    };
  }

  async sendSMS(
    from: string,
    to: string,
    text: string
  ): Promise<{ messageId: string; status: string; cost: number }> {
    return {
      messageId: `msg_mock_${Date.now()}`,
      status: 'delivered',
      cost: 0.0075,
    };
  }

  async initiateVoiceCall(
    from: string,
    to: string,
    webrtcClientToken: string
  ): Promise<{ callControlId: string; status: string }> {
    return {
      callControlId: `call_mock_${Date.now()}`,
      status: 'initiated',
    };
  }
}

