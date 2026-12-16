export interface ForgeDialogProps {
  title: string;
  description: string;
  confirmLabel?: string;
  onConfirm?: () => void;
  onCancel?: () => void;
  danger?: boolean;
}
