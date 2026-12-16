export interface ForgeClipRowProps {
  title: string;
  preview: string;
  type: string;
  source: string;
  time: string;
  pinned?: boolean;
  selected?: boolean;
  onClick?: () => void;
}
