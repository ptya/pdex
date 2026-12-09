import { styled } from "@mui/material/styles";
import AppBar, { NEW_VERSION_BAR_OFFSET } from "../ui/AppBar";
import { appBarHeight, appBarHeightMedium } from "../ui/sizes";

const StyledAppBar = styled(AppBar)`
  background: var(--navbar-bg);

  &.dense {
    top: calc(var(--top, 0px) + ${NEW_VERSION_BAR_OFFSET} + ${appBarHeightMedium - appBarHeight}px);
  }
`;

export function PublicNavbar({ dense }: { dense: boolean }) {
  return <StyledAppBar className={dense ? "dense" : undefined} />;
}
