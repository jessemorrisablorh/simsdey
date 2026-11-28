import {
  ESimProvisionResult,
  AvailableNumberDto,
  NumberType,
  NumberCapability,
  RentalBillingPeriod,
} from '../types/telecom';

export interface ITelecomProvider {
  readonly providerId: string;
  readonly providerName: string;

  getAvailableNumbers(
    countryCode: string,
    type?: NumberType,
    capability?: NumberCapability
  ): Promise<AvailableNumberDto[]>;

  purchaseNumber(
    userId: string,
    phoneNumber: string,
    billingPeriod: RentalBillingPeriod
  ): Promise<{ numberId: string; externalRef: string }>;

  releaseNumber(externalRef: string): Promise<boolean>;

  provisionESim(
    userId: string,
    productId: string,
    countryCode: string,
    dataMb: number,
    days: number
  ): Promise<ESimProvisionResult>;

  sendSMS(
    from: string,
    to: string,
    text: string
  ): Promise<{ messageId: string; status: string; cost: number }>;

  initiateVoiceCall(
    from: string,
    to: string,
    webrtcClientToken: string
  ): Promise<{ callControlId: string; status: string }>;
}

