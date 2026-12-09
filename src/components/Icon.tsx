import {
  Bot, BookOpen, Calendar, CheckSquare, Coins, Film, Filter, Folder, Heart,
  House, Layers, Plane, Target, Users, UsersRound, Wallet, type LucideProps,
} from "lucide-react";
import type { IconName } from "@/lib/spaces";

const MAP = {
  home: House, calendar: Calendar, check: CheckSquare, wallet: Wallet, heart: Heart,
  target: Target, book: BookOpen, plane: Plane, users: Users, folder: Folder, film: Film,
  layers: Layers, coins: Coins, team: UsersRound, bot: Bot, funnel: Filter,
} satisfies Record<IconName, unknown>;

export function Icon({ name, ...props }: { name: IconName } & LucideProps) {
  const C = MAP[name];
  return <C size={18} strokeWidth={1.8} aria-hidden {...props} />;
}
