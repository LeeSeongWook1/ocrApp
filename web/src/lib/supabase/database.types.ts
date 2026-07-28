export type ReceiptStatus = "draft" | "review" | "confirmed" | "rejected";

export interface ReceiptRow {
  id: string;
  organization_id: string;
  created_by: string;
  merchant_name: string;
  business_number: string | null;
  address: string | null;
  phone: string | null;
  paid_at: string;
  payment_method: string | null;
  subtotal: number;
  tax: number;
  total: number;
  category: string | null;
  project_name: string | null;
  memo: string | null;
  status: ReceiptStatus;
  raw_ocr_text: string | null;
  ocr_confidence: number | null;
  latitude: number | null;
  longitude: number | null;
  version: number;
  created_at: string;
  updated_at: string;
  deleted_at: string | null;
}
