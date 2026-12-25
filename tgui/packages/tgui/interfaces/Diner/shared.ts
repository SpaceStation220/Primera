import type { BooleanLike } from 'tgui-core/react';
import type { BackendState } from '../../events/types';
import type { RegisterData } from '../DinerRegister';
import type { SupplyData } from '../DinerSupply';

export type Account = {
  balance: number;
  can_manage: BooleanLike;
  signed_in: BooleanLike;
  manager_name: string | null;
};

export type DinerData = RegisterData | SupplyData;
export type Act = BackendState<DinerData>['act'];

const numberFormat = new Intl.NumberFormat('ru-RU');

export function credits(amount: number) {
  return `${numberFormat.format(amount)}\u00a0кр.`;
}
