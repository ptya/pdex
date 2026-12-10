import { styled } from "@mui/material/styles";
import AppBar from "../ui/AppBar";
import { appBarHeight, appBarHeightMedium } from "../ui/sizes";

const StyledAppBar = styled(AppBar)`
  background: var(--navbar-bg);
  transition: top 200ms ease;

  &.dense {
    top: ${appBarHeightMedium - appBarHeight}px;
  }
`;

export function PrivateNavbar({ dense }: { dense: boolean }) {
  return <StyledAppBar className={dense ? "dense" : undefined} />;
}
